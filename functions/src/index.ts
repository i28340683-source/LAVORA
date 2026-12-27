import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import { AccessToken } from "livekit-server-sdk";

initializeApp();
const db = getFirestore();
const livekitApiKey = defineSecret("LIVEKIT_API_KEY");
const livekitApiSecret = defineSecret("LIVEKIT_API_SECRET");
const livekitUrl = defineSecret("LIVEKIT_URL");

function requireUid(request: { auth?: { uid: string } | null }): string {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "يجب تسجيل الدخول أولاً.");
  }
  return request.auth.uid;
}

async function requireActiveUser(uid: string) {
  const snap = await db.collection("users").doc(uid).get();
  if (!snap.exists || snap.data()?.accountStatus !== "active") {
    throw new HttpsError("permission-denied", "الحساب غير نشط أو غير موجود.");
  }
  return snap.data()!;
}



export const completeRegistration = onCall(async (request) => {
  const uid = requireUid(request);
  const authEmail = request.auth?.token.email;
  if (typeof authEmail !== "string" || !authEmail) {
    throw new HttpsError("failed-precondition", "يجب تأكيد البريد الإلكتروني.");
  }

  const code = String(request.data?.code ?? "").trim().toUpperCase();
  let inviterRef: FirebaseFirestore.DocumentReference | null = null;
  if (code) {
    if (code.length > 32) {
      throw new HttpsError("invalid-argument", "رمز الدعوة غير صالح.");
    }
    const matches = await db.collection("users")
      .where("inviteCode", "==", code)
      .limit(1)
      .get();
    if (matches.empty) {
      throw new HttpsError("not-found", "رمز الدعوة غير صحيح.");
    }
    inviterRef = matches.docs[0].ref;
    if (inviterRef.id === uid) {
      throw new HttpsError("failed-precondition", "لا يمكنك استخدام رمزك الخاص.");
    }
  }

  const userRef = db.collection("users").doc(uid);
  await db.runTransaction(async (transaction) => {
    const existing = await transaction.get(userRef);
    if (existing.exists) return;

    if (inviterRef) {
      const inviter = await transaction.get(inviterRef);
      if (!inviter.exists || inviter.data()?.accountStatus !== "active") {
        throw new HttpsError("failed-precondition", "صاحب رمز الدعوة غير نشط.");
      }
      transaction.update(inviterRef, {
        invitedCount: FieldValue.increment(1)
      });
    }

    transaction.create(userRef, {
      uid,
      email: authEmail,
      role: "user",
      accountStatus: "active",
      createdAt: FieldValue.serverTimestamp(),
      inviteCode: "LAV-" + uid.toUpperCase(),
      invitedCount: 0,
      invitationRewards: 0,
      ...(inviterRef ? { invitedBy: inviterRef.id, invitationCodeUsed: code } : {})
    });
  });
  return { success: true };
});

export const validateInvitationCode = onCall(async (request) => {
  const code = String(request.data?.code ?? "").trim().toUpperCase();
  if (!code || code.length > 32) {
    throw new HttpsError("invalid-argument", "رمز الدعوة غير صالح.");
  }
  const matches = await db.collection("users")
    .where("inviteCode", "==", code)
    .limit(1)
    .get();
  return { valid: !matches.empty };
});

export const applyInvitationCode = onCall(async (request) => {
  const uid = requireUid(request);
  await requireActiveUser(uid);
  const code = String(request.data?.code ?? "").trim().toUpperCase();
  if (!code || code.length > 32) {
    throw new HttpsError("invalid-argument", "رمز الدعوة غير صالح.");
  }

  const matches = await db.collection("users")
    .where("inviteCode", "==", code)
    .limit(1)
    .get();
  if (matches.empty) {
    throw new HttpsError("not-found", "رمز الدعوة غير صحيح.");
  }

  const inviterRef = matches.docs[0].ref;
  const inviteeRef = db.collection("users").doc(uid);
  if (inviterRef.id === uid) {
    throw new HttpsError("failed-precondition", "لا يمكنك استخدام رمزك الخاص.");
  }

  await db.runTransaction(async (transaction) => {
    const invitee = await transaction.get(inviteeRef);
    const inviter = await transaction.get(inviterRef);
    if (!invitee.exists || !inviter.exists) {
      throw new HttpsError("not-found", "الحساب غير موجود.");
    }
    if (invitee.data()?.invitedBy) {
      throw new HttpsError("already-exists", "تم استخدام رمز دعوة مسبقاً.");
    }
    if (inviter.data()?.accountStatus !== "active") {
      throw new HttpsError("failed-precondition", "حساب صاحب الدعوة غير نشط.");
    }
    transaction.update(inviteeRef, {
      invitedBy: inviterRef.id,
      invitationCodeUsed: code
    });
    transaction.update(inviterRef, {
      invitedCount: FieldValue.increment(1)
    });
  });
  return { success: true };
});

export const createRoom = onCall(async (request) => {
  const uid = requireUid(request);
  const user = await requireActiveUser(uid);
  const title = String(request.data?.title ?? "").trim();
  if (title.length < 2 || title.length > 60) {
    throw new HttpsError("invalid-argument", "اسم الغرفة يجب أن يكون بين حرفين و60 حرفاً.");
  }

  const roomRef = db.collection("rooms").doc();
  await roomRef.create({
    roomId: roomRef.id,
    title,
    hostUid: uid,
    hostName: String(user.displayName ?? "مضيف LAVORA").slice(0, 40),
    status: "open",
    speakers: [uid],
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp()
  });
  return { roomId: roomRef.id };
});

export const createRoomToken = onCall(
  { secrets: [livekitApiKey, livekitApiSecret] },
  async (request) => {
    const uid = requireUid(request);
    await requireActiveUser(uid);
    const roomId = String(request.data?.roomId ?? "").trim();
    if (!roomId || roomId.length > 128) {
      throw new HttpsError("invalid-argument", "معرّف الغرفة غير صالح.");
    }

    const roomSnap = await db.collection("rooms").doc(roomId).get();
    if (!roomSnap.exists || roomSnap.data()?.status !== "open") {
      throw new HttpsError("not-found", "الغرفة غير موجودة أو مغلقة.");
    }
    const room = roomSnap.data()!;
    const speakers = Array.isArray(room.speakers) ? room.speakers : [];
    const canPublish = room.hostUid === uid || speakers.includes(uid);

    const token = new AccessToken(livekitApiKey.value(), livekitApiSecret.value(), {
      identity: uid,
      ttl: "1h"
    });
    token.addGrant({
      roomJoin: true,
      room: roomId,
      canPublish,
      canSubscribe: true,
      canPublishData: true
    });

    return {
      serverUrl: livekitUrl.value(),
      token: await token.toJwt(),
      canPublish
    };
  }
);

export const closeRoom = onCall(async (request) => {
  const uid = requireUid(request);
  await requireActiveUser(uid);
  const roomId = String(request.data?.roomId ?? "").trim();
  if (!roomId) throw new HttpsError("invalid-argument", "معرّف الغرفة مطلوب.");

  const ref = db.collection("rooms").doc(roomId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "الغرفة غير موجودة.");
  if (snap.data()?.hostUid !== uid) {
    throw new HttpsError("permission-denied", "إغلاق الغرفة متاح لمضيفها فقط.");
  }
  await ref.update({ status: "closed", closedAt: FieldValue.serverTimestamp() });
  return { success: true };
});
