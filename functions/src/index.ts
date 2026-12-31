import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue, type DocumentReference } from "firebase-admin/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import { AccessToken, RoomServiceClient } from "livekit-server-sdk";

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



export const publishAppAnnouncement = onCall(async (request) => {
  const actorUid = requireUid(request);
  const actor = await requireActiveUser(actorUid);
  if (!["owner", "superAdmin"].includes(String(actor.role))) {
    throw new HttpsError("permission-denied", "نشر إعلانات تحديث LAVORA متاح لصاحب التطبيق وSuper Admin فقط.");
  }
  const title = String(request.data?.title ?? "").trim();
  const message = String(request.data?.message ?? "").trim();
  const imageUrl = String(request.data?.imageUrl ?? "").trim();
  if (title.length < 3 || title.length > 100 || message.length < 5 || message.length > 2000 ||
      imageUrl.length > 2048 || (imageUrl && !imageUrl.startsWith("https://"))) {
    throw new HttpsError("invalid-argument", "عنوان الإعلان أو نصه أو رابط صورته غير صالح.");
  }
  const announcementRef = db.collection("appAnnouncements").doc();
  await announcementRef.create({
    title, message, imageUrl: imageUrl || null,
    published: true, createdBy: actorUid,
    publishedAt: FieldValue.serverTimestamp(),
    createdAt: FieldValue.serverTimestamp()
  });
  await db.collection("adminAuditLogs").add({
    action: "app_announcement_published", actorUid,
    announcementId: announcementRef.id, title,
    createdAt: FieldValue.serverTimestamp()
  });
  return { success: true, announcementId: announcementRef.id };
});

const profileCountryNames: Record<string, string> = {
  LB: "لبنان",
  SY: "سوريا",
  EG: "مصر",
  IQ: "العراق",
  PS: "فلسطين",
  JO: "الأردن",
  SA: "السعودية",
  AE: "الإمارات",
  KW: "الكويت",
  QA: "قطر",
  BH: "البحرين",
  OM: "عُمان",
  YE: "اليمن",
  SD: "السودان",
  LY: "ليبيا",
  TN: "تونس",
  DZ: "الجزائر",
  MA: "المغرب",
  MR: "موريتانيا",
  SO: "الصومال",
  DJ: "جيبوتي",
  KM: "جزر القمر",
  IN: "الهند",
  PK: "باكستان",
  BD: "بنغلاديش",
};

export const completeRegistration = onCall(async (request) => {
  const uid = requireUid(request);
  const authEmail = request.auth?.token.email;
  const authPhoneNumber = request.auth?.token.phone_number;
  // Firebase phone authentication only issues this claim after SMS verification.
  // Email accounts must have a verified email address before a profile is created.
  const emailVerified = request.auth?.token.email_verified === true;
  const hasVerifiedEmail = typeof authEmail === "string" && authEmail.length > 0 && emailVerified;
  const hasVerifiedPhone = typeof authPhoneNumber === "string" && authPhoneNumber.length > 0;
  if (!hasVerifiedEmail && !hasVerifiedPhone) {
    throw new HttpsError(
      "failed-precondition",
      "يجب تأكيد البريد الإلكتروني أو رقم الهاتف قبل إنشاء الحساب."
    );
  }

  const code = String(request.data?.code ?? "").trim().toUpperCase();
  const displayName = String(request.data?.displayName ?? "").trim();
  const countryCode = String(request.data?.countryCode ?? "").trim().toUpperCase();
  const birthDate = String(request.data?.birthDate ?? "").trim();
  const age = Number(request.data?.age);
  const photoUrl = String(request.data?.photoUrl ?? "").trim();
  if (displayName.length < 2 || displayName.length > 40 ||
      !profileCountryNames[countryCode] ||
      !/^\d{4}-\d{2}-\d{2}$/.test(birthDate) ||
      !Number.isInteger(age) || age < 0 || age > 120 ||
      photoUrl.length > 2048 || (photoUrl && !photoUrl.startsWith("https://"))) {
    throw new HttpsError("invalid-argument", "يرجى إكمال الاسم والبلد وتاريخ الميلاد بصورة صحيحة.");
  }
  let inviterRef: DocumentReference | null = null;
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
      role: "user",
      accountStatus: "active",
      createdAt: FieldValue.serverTimestamp(),
      inviteCode: "LAV-" + uid.toUpperCase(),
      invitedCount: 0,
      invitationRewards: 0,
      displayName, countryCode, birthDate, age,
      ...(photoUrl ? { photoUrl } : {}),
      ...(inviterRef ? { invitedBy: inviterRef.id, invitationCodeUsed: code } : {})
    });
  });
  await db.collection("publicProfiles").doc(uid).set({
    uid, displayName, countryCode, age, photoUrl,
    updatedAt: FieldValue.serverTimestamp()
  }, { merge: true });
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


type LavoraRole = "owner" | "superAdmin" | "deputyAdmin" | "admin" | "bd" | "customerService" | "manager" | "user";

export const setUserRole = onCall(async (request) => {
  const actorUid = requireUid(request);
  await requireActiveUser(actorUid);
  const targetUid = String(request.data?.targetUid ?? "").trim();
  const newRole = String(request.data?.role ?? "") as LavoraRole;
  const validRoles: LavoraRole[] = ["owner", "superAdmin", "deputyAdmin", "admin", "bd", "customerService", "manager", "user"];
  if (!targetUid || !validRoles.includes(newRole) || newRole === "owner") {
    throw new HttpsError("invalid-argument", "بيانات الترقية غير صالحة.");
  }
  if (targetUid === actorUid) {
    throw new HttpsError("failed-precondition", "لا يمكنك تغيير رتبتك بنفسك.");
  }

  const actor = (await db.collection("users").doc(actorUid).get()).data();
  const actorRole = actor?.role as LavoraRole;
  const canGrantRole =
    actorRole === "owner" ||
    (actorRole === "superAdmin" && ["admin", "bd", "customerService", "manager", "user"].includes(newRole)) ||
    (actorRole === "deputyAdmin" && ["bd", "customerService", "manager", "user"].includes(newRole)) ||
    (actorRole === "admin" && ["bd", "user"].includes(newRole));
  if (!canGrantRole) {
    throw new HttpsError("permission-denied", "ليست لديك صلاحية منح هذه الرتبة.");
  }

  const targetRef = db.collection("users").doc(targetUid);
  await db.runTransaction(async (transaction) => {
    const target = await transaction.get(targetRef);
    if (!target.exists) throw new HttpsError("not-found", "المستخدم غير موجود.");
    const oldRole = String(target.data()?.role ?? "user");
    const canManageTarget =
      (actorRole === "owner" && oldRole !== "owner") ||
      (actorRole === "superAdmin" &&
        ["admin", "bd", "customerService", "manager", "user"].includes(oldRole)) ||
      (actorRole === "deputyAdmin" && ["bd", "customerService", "manager", "user"].includes(oldRole)) ||
      (actorRole === "admin" && ["bd", "user"].includes(oldRole));
    if (!canManageTarget) {
      throw new HttpsError("permission-denied", "لا يمكنك تعديل رتبة هذا المستخدم أو خفض صلاحياته.");
    }
    transaction.update(targetRef, { role: newRole, roleUpdatedAt: FieldValue.serverTimestamp(), roleUpdatedBy: actorUid });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: "role_changed",
      actorUid,
      targetUid,
      oldRole,
      newRole,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true };
});

export const setCustomerServiceBadge = onCall(async (request) => {
  const actorUid = requireUid(request);
  await requireActiveUser(actorUid);
  const actor = (await db.collection("users").doc(actorUid).get()).data();
  if (!["owner", "superAdmin"].includes(String(actor?.role))) {
    throw new HttpsError("permission-denied", "هذه الصلاحية لصاحب التطبيق وSuper Admin فقط.");
  }

  const targetUid = String(request.data?.targetUid ?? "").trim();
  const enabled = request.data?.enabled;
  if (!targetUid || typeof enabled !== "boolean") {
    throw new HttpsError("invalid-argument", "بيانات شارة خدمة العملاء غير صالحة.");
  }
  const targetRef = db.collection("users").doc(targetUid);
  await db.runTransaction(async (transaction) => {
    const target = await transaction.get(targetRef);
    if (!target.exists) throw new HttpsError("not-found", "المستخدم غير موجود.");
    transaction.update(targetRef, {
      "badges.customerService": enabled,
      badgeUpdatedAt: FieldValue.serverTimestamp(),
      badgeUpdatedBy: actorUid
    });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: "customer_service_badge_changed",
      actorUid,
      targetUid,
      enabled,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true };
});


function utcDayKey(date = new Date()): string {
  return date.toISOString().slice(0, 10);
}

function previousUtcDay(day: string): string {
  const date = new Date(day + "T00:00:00.000Z");
  date.setUTCDate(date.getUTCDate() - 1);
  return utcDayKey(date);
}

function rewardForStreak(streak: number): { type: "coins" | "frame" | "entrance"; amount?: number; itemId?: string; label: string } {
  return { type: "coins", amount: 5000, label: "كوينز يومية" };
}

export const dailyRewardStatus = onCall(async (request) => {
  const uid = requireUid(request);
  const user = await requireActiveUser(uid);
  const today = utcDayKey();
  const lastDay = typeof user.dailyRewardLastClaimDate === "string" ? user.dailyRewardLastClaimDate : "";
  const claimedToday = lastDay === today;
  const streak = Number(user.dailyRewardStreak ?? 0);
  const nextStreak = claimedToday ? streak : (lastDay === previousUtcDay(today) ? streak + 1 : 1);
  return {
    claimedToday,
    streak,
    nextStreak,
    nextReward: rewardForStreak(nextStreak),
    resetTimezone: "UTC"
  };
});

export const claimDailyReward = onCall(async (request) => {
  const uid = requireUid(request);
  const today = utcDayKey();
  const userRef = db.collection("users").doc(uid);
  const walletRef = db.collection("wallets").doc(uid);
  const claimRef = db.collection("dailyRewardClaims").doc(uid + "_" + today);

  const result = await db.runTransaction(async (transaction) => {
    const userSnap = await transaction.get(userRef);
    const walletSnap = await transaction.get(walletRef);
    const claimSnap = await transaction.get(claimRef);
    if (!userSnap.exists || userSnap.data()?.accountStatus !== "active") {
      throw new HttpsError("permission-denied", "الحساب غير نشط أو غير موجود.");
    }
    if (claimSnap.exists || userSnap.data()?.dailyRewardLastClaimDate === today) {
      throw new HttpsError("already-exists", "لقد استلمت مكافأة اليوم. عُد غداً.");
    }

    const user = userSnap.data()!;
    const lastDay = typeof user.dailyRewardLastClaimDate === "string" ? user.dailyRewardLastClaimDate : "";
    const oldStreak = Number(user.dailyRewardStreak ?? 0);
    const streak = lastDay === previousUtcDay(today) ? oldStreak + 1 : 1;
    const reward = rewardForStreak(streak);

    if (reward.type === "coins") {
      transaction.set(walletRef, {
        uid,
        coins: FieldValue.increment(reward.amount ?? 0),
        updatedAt: FieldValue.serverTimestamp()
      }, { merge: true });
      const ledgerRef = db.collection("walletTransactions").doc();
      transaction.create(ledgerRef, {
        uid,
        type: "daily_reward",
        description: "مكافأة تسجيل الدخول اليومي",
        coinsDelta: reward.amount ?? 0,
        earningsDelta: 0,
        claimId: claimRef.id,
        createdAt: FieldValue.serverTimestamp()
      });
    } else {
      const inventoryKey = reward.type === "frame" ? "frames" : "entrances";
      transaction.update(userRef, {
        [`inventory.${inventoryKey}`]: FieldValue.arrayUnion(reward.itemId)
      });
    }

    transaction.update(userRef, {
      dailyRewardLastClaimDate: today,
      dailyRewardStreak: streak
    });
    transaction.create(claimRef, {
      uid,
      day: today,
      streak,
      reward,
      createdAt: FieldValue.serverTimestamp()
    });
    return { success: true, streak, reward, claimedToday: true };
  });
  return result;
});

const roomCountryNames: Record<string, string> = {
  LB: "لبنان",
  SY: "سوريا",
  EG: "مصر",
  IQ: "العراق",
  PS: "فلسطين",
  JO: "الأردن",
  SA: "السعودية",
  AE: "الإمارات",
  KW: "الكويت",
  QA: "قطر",
  BH: "البحرين",
  OM: "عُمان",
  YE: "اليمن",
  SD: "السودان",
  LY: "ليبيا",
  TN: "تونس",
  DZ: "الجزائر",
  MA: "المغرب",
  MR: "موريتانيا",
  SO: "الصومال",
  DJ: "جيبوتي",
  KM: "جزر القمر",
  IN: "الهند",
  PK: "باكستان",
  BD: "بنغلاديش",
};

export const createRoom = onCall(async (request) => {
  const uid = requireUid(request);
  const user = await requireActiveUser(uid);
  const title = String(request.data?.title ?? "").trim();
  const micCapacity = Number(request.data?.micCapacity ?? 12);
  const imageUrl = String(request.data?.imageUrl ?? "").trim();
  const popularImageUrl = String(request.data?.popularImageUrl ?? "").trim();
  const countryCode = String(request.data?.countryCode ?? "LB").trim().toUpperCase();
  if (!roomCountryNames[countryCode]) {
    throw new HttpsError("invalid-argument", "رمز بلد الغرفة غير صالح.");
  }
  if ([imageUrl, popularImageUrl].some((url) => url.length > 2048 || (url && !url.startsWith("https://")))) {
    throw new HttpsError("invalid-argument", "رابط صورة الغرفة أو صورة الشائعة غير صالح.");
  }
  if (title.length < 2 || title.length > 60) {
    throw new HttpsError("invalid-argument", "اسم الغرفة يجب أن يكون بين حرفين و60 حرفاً.");
  }
  if (!Number.isInteger(micCapacity) || micCapacity < 1 || micCapacity > 60) {
    throw new HttpsError("invalid-argument", "عدد مقاعد الميكروفون يجب أن يكون بين 1 و60.");
  }

  const roomRef = db.collection("rooms").doc();
  await roomRef.create({
    roomId: roomRef.id,
    title,
    micCapacity,
    countryCode,
    countryName: roomCountryNames[countryCode],
    ...(imageUrl ? { imageUrl } : {}),
    hostUid: uid,
    hostName: String(user.displayName ?? "مضيف LAVORA").slice(0, 40),
    hostPhotoUrl: popularImageUrl || String(user.popularImageUrl ?? user.photoUrl ?? ""),
    ...(popularImageUrl ? { popularImageUrl } : {}),
    isPopular: user.isPopular === true || user.popular === true,
    status: "open",
    speakers: [uid],
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp()
  });
  return { roomId: roomRef.id };
});

export const updateRoomSettings = onCall(async (request) => {
  const actorUid = requireUid(request);
  const actor = await requireActiveUser(actorUid);
  const roomId = String(request.data?.roomId ?? "").trim();
  const title = String(request.data?.title ?? "").trim();
  const level = Number(request.data?.roomLevel ?? 1);
  const moderatorUid = String(request.data?.moderatorUid ?? "").trim();
  const imageUrl = String(request.data?.imageUrl ?? "").trim();
  const popularImageUrl = String(request.data?.popularImageUrl ?? "").trim();
  const allowEntranceEffects = request.data?.allowEntranceEffects !== false;
  const allowGiftEffects = request.data?.allowGiftEffects !== false;
  const countryCode = String(request.data?.countryCode ?? 'LB').trim().toUpperCase();
  if (!roomCountryNames[countryCode]) throw new HttpsError('invalid-argument', 'بلد الغرفة غير مدعوم.');
  if (!roomId || roomId.length > 128 || title.length < 2 || title.length > 60 ||
      !Number.isInteger(level) || level < 1 || level > 100 ||
      moderatorUid.length > 128 ||
      [imageUrl, popularImageUrl].some((url) => url.length > 2048 || (url && !url.startsWith("https://")))) {
    throw new HttpsError("invalid-argument", "بيانات إعدادات الغرفة أو الصور غير صالحة.");
  }
  const roomRef = db.collection("rooms").doc(roomId);
  const ownerRef = db.collection("users").doc(actorUid);
  await db.runTransaction(async (transaction) => {
    const roomSnap = await transaction.get(roomRef);
    const ownerSnap = await transaction.get(ownerRef);
    if (!roomSnap.exists || roomSnap.data()?.status !== "open") {
      throw new HttpsError("not-found", "الغرفة غير موجودة أو مغلقة.");
    }
    const room = roomSnap.data()!;
    const isHost = String(room.hostUid ?? "") === actorUid;
    const isGlobalAdmin = ["owner", "superAdmin"].includes(String(actor.role));
    if (!isHost && !isGlobalAdmin) {
      throw new HttpsError("permission-denied", "إعدادات الغرفة متاحة لمالكها والإدارة العليا فقط.");
    }
    if (moderatorUid) {
      const moderatorRef = db.collection("users").doc(moderatorUid);
      const moderatorSnap = await transaction.get(moderatorRef);
      if (!moderatorSnap.exists || moderatorSnap.data()?.accountStatus !== "active") {
        throw new HttpsError("not-found", "حساب مشرف الغرفة غير موجود أو غير نشط.");
      }
    }
    const updates: Record<string, unknown> = {
      title,
      roomLevel: level,
      allowEntranceEffects,
      allowGiftEffects,
      countryCode,
      countryName: roomCountryNames[countryCode],
      updatedAt: FieldValue.serverTimestamp()
    };
    if (moderatorUid) updates.moderatorUid = moderatorUid;
    else updates.moderatorUid = FieldValue.delete();
    if (imageUrl) updates.imageUrl = imageUrl;
    if (popularImageUrl) {
      updates.hostPhotoUrl = popularImageUrl;
      transaction.update(ownerRef, { popularImageUrl, updatedAt: FieldValue.serverTimestamp() });
    }
    transaction.update(roomRef, updates);
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: "room_settings_updated", actorUid, roomId, title,
      roomLevel: level, moderatorUid: moderatorUid || null,
      backgroundChanged: !!imageUrl, popularImageChanged: !!popularImageUrl,
      allowEntranceEffects, allowGiftEffects, countryCode,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, title, roomLevel: level, moderatorUid, countryCode, countryName: roomCountryNames[countryCode], imageUrl, popularImageUrl };
});

export const sendRoomReaction = onCall(async (request) => {
  const uid = requireUid(request);
  await requireActiveUser(uid);
  const roomId = String(request.data?.roomId ?? "").trim();
  const emoji = String(request.data?.emoji ?? "");
  const allowed = ["👏", "❤️", "😂", "🔥", "😍", "🎉", "😘", "🤩"];
  if (!roomId || roomId.length > 128 || !allowed.includes(emoji)) {
    throw new HttpsError("invalid-argument", "التفاعل غير صالح.");
  }
  const roomRef = db.collection("rooms").doc(roomId);
  const reactionRef = roomRef.collection("reactions").doc();
  await db.runTransaction(async (transaction) => {
    const room = await transaction.get(roomRef);
    if (!room.exists || room.data()?.status !== "open") {
      throw new HttpsError("not-found", "الغرفة غير موجودة أو مغلقة.");
    }
    transaction.create(reactionRef, {
      uid, emoji, createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true };
});

export const setRoomMusic = onCall(async (request) => {
  const actorUid = requireUid(request);
  const actor = await requireActiveUser(actorUid);
  const roomId = String(request.data?.roomId ?? "").trim();
  const songUrl = String(request.data?.songUrl ?? "").trim();
  const songName = String(request.data?.songName ?? "").trim();
  if (!roomId || roomId.length > 128 || songUrl.length > 2048 ||
      (songUrl && !songUrl.startsWith("https://")) || songName.length > 160) {
    throw new HttpsError("invalid-argument", "بيانات الأغنية غير صالحة.");
  }
  const roomRef = db.collection("rooms").doc(roomId);
  await db.runTransaction(async (transaction) => {
    const roomSnap = await transaction.get(roomRef);
    if (!roomSnap.exists || roomSnap.data()?.status !== "open") {
      throw new HttpsError("not-found", "الغرفة غير موجودة أو مغلقة.");
    }
    const room = roomSnap.data()!;
    const isHost = String(room.hostUid ?? "") === actorUid;
    const isGlobalAdmin = ["owner", "superAdmin"].includes(String(actor.role));
    if (!isHost && !isGlobalAdmin) {
      throw new HttpsError("permission-denied", "التحكم بأغاني الغرفة متاح للمضيف والإدارة العليا فقط.");
    }
    transaction.update(roomRef, {
      sharedSongUrl: songUrl || FieldValue.delete(),
      sharedSongName: songUrl ? songName : FieldValue.delete(),
      sharedSongUpdatedAt: FieldValue.serverTimestamp(),
      sharedSongBy: songUrl ? actorUid : FieldValue.delete()
    });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: songUrl ? "room_shared_music_started" : "room_shared_music_stopped",
      actorUid, roomId, songName: songUrl ? songName : null,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, playing: !!songUrl, songName: songUrl ? songName : "" };
});

export const toggleFollowUser = onCall(async (request) => {
  const actorUid = requireUid(request);
  await requireActiveUser(actorUid);
  const targetUid = String(request.data?.targetUid ?? "").trim();
  if (!targetUid || targetUid.length > 128 || targetUid === actorUid) {
    throw new HttpsError("invalid-argument", "حساب المتابعة غير صالح.");
  }
  const actorRef = db.collection("users").doc(actorUid);
  const targetRef = db.collection("users").doc(targetUid);
  const following = await db.runTransaction(async (transaction) => {
    const actorSnap = await transaction.get(actorRef);
    const targetSnap = await transaction.get(targetRef);
    if (!actorSnap.exists || !targetSnap.exists ||
        targetSnap.data()?.accountStatus !== "active") {
      throw new HttpsError("not-found", "الحساب المطلوب غير موجود أو غير نشط.");
    }
    const current = Array.isArray(actorSnap.data()?.followingUids)
      ? actorSnap.data()!.followingUids.map((value: unknown) => String(value))
      : [];
    const alreadyFollowing = current.includes(targetUid);
    transaction.update(actorRef, {
      followingUids: alreadyFollowing
        ? FieldValue.arrayRemove(targetUid)
        : FieldValue.arrayUnion(targetUid),
      updatedAt: FieldValue.serverTimestamp()
    });
    transaction.update(targetRef, {
      followersCount: FieldValue.increment(alreadyFollowing ? -1 : 1),
      updatedAt: FieldValue.serverTimestamp()
    });
    return !alreadyFollowing;
  });
  return { success: true, following };
});

export const createRoomToken = onCall(
  { secrets: [livekitApiKey, livekitApiSecret, livekitUrl] },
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


async function hasLiveMicrophone(roomId: string, uid: string): Promise<boolean> {
  const service = new RoomServiceClient(livekitUrl.value(), livekitApiKey.value(), livekitApiSecret.value());
  const participants = await service.listParticipants(roomId);
  const participant = participants.find((item) => item.identity === uid);
  if (!participant) return false;
  return (participant.tracks ?? []).some((track) =>
    String(track.source).toUpperCase().includes("MICROPHONE") && track.muted !== true
  );
}

const MIC_DAILY_TARGET_SECONDS = 2 * 60 * 60;
const MIC_DAILY_REWARD_COINS = 50000;
const MIC_HEARTBEAT_MAX_SECONDS = 90;

export const startMicRewardSession = onCall(
  { secrets: [livekitApiKey, livekitApiSecret, livekitUrl] },
  async (request) => {
  const uid = requireUid(request);
  await requireActiveUser(uid);
  const roomId = String(request.data?.roomId ?? "").trim();
  if (!roomId) throw new HttpsError("invalid-argument", "معرّف الغرفة مطلوب.");
  const roomSnap = await db.collection("rooms").doc(roomId).get();
  if (!roomSnap.exists || roomSnap.data()?.status !== "open" ||
      roomSnap.data()?.hostUid !== uid) {
    throw new HttpsError("permission-denied", "مكافأة المايك متاحة لمضيف الغرفة فقط.");
  }
  if (!(await hasLiveMicrophone(roomId, uid))) {
    throw new HttpsError("failed-precondition", "يجب تشغيل الميكروفون فعلياً داخل الغرفة لبدء المهمة.");
  }
  const today = utcDayKey();
  const sessionRef = db.collection("micRewardSessions").doc(uid);
  await db.runTransaction(async (transaction) => {
    const snap = await transaction.get(sessionRef);
    const data = snap.data();
    const lastBeat = data?.lastHeartbeatAt;
    const staleSession = !lastBeat || typeof lastBeat.toMillis !== "function" ||
      Date.now() - lastBeat.toMillis() > MIC_HEARTBEAT_MAX_SECONDS * 1000;
    if (data?.active === true && data.roomId !== roomId && !staleSession) {
      throw new HttpsError("failed-precondition", "لديك جلسة مايك نشطة في غرفة أخرى.");
    }
    transaction.set(sessionRef, {
      uid, roomId, active: true,
      day: today,
      accumulatedSeconds: data?.day === today ? Number(data.accumulatedSeconds ?? 0) : 0,
      rewarded: data?.day === today ? data.rewarded === true : false,
      lastHeartbeatAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp()
    }, { merge: true });
  });
  return { success: true, dailyTargetSeconds: MIC_DAILY_TARGET_SECONDS, rewardCoins: MIC_DAILY_REWARD_COINS };
  }
);

async function updateMicRewardSession(uid: string, stop: boolean) {
  const sessionRef = db.collection("micRewardSessions").doc(uid);
  const userRef = db.collection("users").doc(uid);
  const walletRef = db.collection("wallets").doc(uid);
  const today = utcDayKey();
  return db.runTransaction(async (transaction) => {
    const sessionSnap = await transaction.get(sessionRef);
    const userSnap = await transaction.get(userRef);
    if (!userSnap.exists || userSnap.data()?.accountStatus !== "active") {
      throw new HttpsError("permission-denied", "الحساب غير نشط.");
    }
    if (!sessionSnap.exists || sessionSnap.data()?.active !== true) {
      return { success: true, active: false, rewarded: false, accumulatedSeconds: 0 };
    }
    const session = sessionSnap.data()!;
    const last = session.lastHeartbeatAt;
    const elapsed = last && typeof last.toMillis === "function"
      ? Math.max(0, Math.min(MIC_HEARTBEAT_MAX_SECONDS, Math.floor((Date.now() - last.toMillis()) / 1000)))
      : 0;
    const sameDay = session.day === today;
    const accumulated = (sameDay ? Number(session.accumulatedSeconds ?? 0) : 0) + elapsed;
    const alreadyRewarded = sameDay && session.rewarded === true;
    let rewardedNow = false;
    if (!alreadyRewarded && accumulated >= MIC_DAILY_TARGET_SECONDS) {
      const claimRef = db.collection("micRewardClaims").doc(uid + "_" + today);
      const claimSnap = await transaction.get(claimRef);
      if (!claimSnap.exists) {
        transaction.set(walletRef, {
          uid,
          coins: FieldValue.increment(MIC_DAILY_REWARD_COINS),
          updatedAt: FieldValue.serverTimestamp()
        }, { merge: true });
        const ledgerRef = db.collection("walletTransactions").doc();
        transaction.create(ledgerRef, {
          uid,
          type: "daily_mic_reward",
          description: "مكافأة إكمال ساعتين مايك يومياً",
          coinsDelta: MIC_DAILY_REWARD_COINS,
          earningsDelta: 0,
          day: today,
          createdAt: FieldValue.serverTimestamp()
        });
        transaction.create(claimRef, {
          uid, day: today, roomId: session.roomId,
          durationSeconds: accumulated,
          coins: MIC_DAILY_REWARD_COINS,
          createdAt: FieldValue.serverTimestamp()
        });
        rewardedNow = true;
      }
    }
    transaction.set(sessionRef, {
      day: today,
      accumulatedSeconds: accumulated,
      rewarded: alreadyRewarded || rewardedNow || (!sameDay ? false : session.rewarded === true),
      active: !stop,
      lastHeartbeatAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp()
    }, { merge: true });
    return {
      success: true,
      active: !stop,
      rewarded: alreadyRewarded || rewardedNow,
      rewardedNow,
      accumulatedSeconds: accumulated,
      requiredSeconds: MIC_DAILY_TARGET_SECONDS,
      rewardCoins: MIC_DAILY_REWARD_COINS
    };
  });
}

export const getMicRewardStatus = onCall(async (request) => {
  const uid = requireUid(request);
  await requireActiveUser(uid);
  const today = utcDayKey();
  const sessionSnap = await db.collection("micRewardSessions").doc(uid).get();
  const claimSnap = await db.collection("micRewardClaims").doc(uid + "_" + today).get();
  const data = sessionSnap.data();
  const sameDay = data?.day === today;
  const last = data?.lastHeartbeatAt;
  const elapsed = sameDay && data?.active === true && last && typeof last.toMillis === "function"
    ? Math.max(0, Math.min(MIC_HEARTBEAT_MAX_SECONDS, Math.floor((Date.now() - last.toMillis()) / 1000)))
    : 0;
  return {
    day: today,
    accumulatedSeconds: (sameDay ? Number(data?.accumulatedSeconds ?? 0) : 0) + elapsed,
    requiredSeconds: MIC_DAILY_TARGET_SECONDS,
    rewardCoins: MIC_DAILY_REWARD_COINS,
    rewarded: claimSnap.exists,
    active: sameDay && data?.active === true
  };
});

export const heartbeatMicRewardSession = onCall(
  { secrets: [livekitApiKey, livekitApiSecret, livekitUrl] },
  async (request) => {
    const uid = requireUid(request);
    const session = await db.collection("micRewardSessions").doc(uid).get();
    const roomId = String(session.data()?.roomId ?? "");
    if (!roomId || !(await hasLiveMicrophone(roomId, uid))) {
      return updateMicRewardSession(uid, true);
    }
    return updateMicRewardSession(uid, false);
  }
);

export const stopMicRewardSession = onCall(async (request) => {
  const uid = requireUid(request);
  return updateMicRewardSession(uid, true);
});

export const closeRoom = onCall(
  { secrets: [livekitApiKey, livekitApiSecret, livekitUrl] },
  async (request) => {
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

    // Close Firestore first so no new LiveKit access tokens can be issued.
    if (snap.data()?.status !== "closed") {
      await ref.update({ status: "closed", closedAt: FieldValue.serverTimestamp() });
    }

    // Delete the LiveKit room to disconnect everyone currently inside it.
    // Check first so retrying this callable after a partial failure is safe.
    const service = new RoomServiceClient(
      livekitUrl.value(),
      livekitApiKey.value(),
      livekitApiSecret.value()
    );
    const activeRooms = await service.listRooms([roomId]);
    if (activeRooms.some((room) => room.name === roomId)) {
      await service.deleteRoom(roomId);
    }

    return { success: true };
  }
);


const supportStaffRoles = ["owner", "superAdmin", "admin", "customerService"];

async function requireSupportStaff(uid: string) {
  const user = await requireActiveUser(uid);
  if (!supportStaffRoles.includes(String(user.role ?? "user"))) {
    throw new HttpsError("permission-denied", "هذه الصفحة مخصصة لفريق خدمة العملاء والإدارة.");
  }
  return user;
}

export const listSupportTickets = onCall(async (request) => {
  const uid = requireUid(request);
  await requireSupportStaff(uid);
  const snapshot = await db.collection("supportTickets")
    .orderBy("createdAt", "desc")
    .limit(50)
    .get();

  return {
    tickets: snapshot.docs.map((doc) => {
      const data = doc.data();
      const createdAt = data.createdAt;
      return {
        id: doc.id,
        uid: String(data.uid ?? ""),
        subject: String(data.subject ?? ""),
        message: String(data.message ?? ""),
        status: String(data.status ?? "open"),
        createdAt: createdAt && typeof createdAt.toDate === "function"
          ? createdAt.toDate().toISOString()
          : null
      };
    })
  };
});

export const updateSupportTicket = onCall(async (request) => {
  const uid = requireUid(request);
  await requireSupportStaff(uid);
  const ticketId = String(request.data?.ticketId ?? "").trim();
  const status = String(request.data?.status ?? "");
  if (!ticketId || ticketId.length > 150 || !["open", "inProgress", "resolved"].includes(status)) {
    throw new HttpsError("invalid-argument", "بيانات تحديث الطلب غير صالحة.");
  }

  const ticketRef = db.collection("supportTickets").doc(ticketId);
  await db.runTransaction(async (transaction) => {
    const ticket = await transaction.get(ticketRef);
    if (!ticket.exists) {
      throw new HttpsError("not-found", "طلب الدعم غير موجود.");
    }
    transaction.update(ticketRef, {
      status,
      handledBy: uid,
      updatedAt: FieldValue.serverTimestamp()
    });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: "support_ticket_status_changed",
      actorUid: uid,
      ticketId,
      status,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true };
});


// Agency management foundation. Financial balances and payouts are deliberately
// excluded here; those require a separately audited payment ledger/provider.
const agencyAdminRoles = ["owner", "superAdmin"];

export const getAgencyDashboard = onCall(async (request) => {
  const uid = requireUid(request);
  const user = await requireActiveUser(uid);
  const role = String(user.role ?? "user");
  const canCreate = agencyAdminRoles.includes(role);
  if (canCreate) {
    const snapshot = await db.collection("agencies")
      .orderBy("createdAt", "desc").limit(50).get();
    const ownAgencyId = String(user.agencyId ?? "");
    let ownAgency: Record<string, unknown> | null = null;
    let ownMembers: Array<Record<string, string>> = [];
    if (ownAgencyId) {
      const ownSnap = await db.collection("agencies").doc(ownAgencyId).get();
      if (ownSnap.exists) {
        ownAgency = {
          id: ownSnap.id,
          name: String(ownSnap.data()?.name ?? ""),
          code: String(ownSnap.data()?.code ?? ""),
          status: String(ownSnap.data()?.status ?? "active"),
          ownerUid: String(ownSnap.data()?.ownerUid ?? "")
        };
        const membersSnap = await db.collection("users").where("agencyId", "==", ownAgencyId).limit(200).get();
        ownMembers = membersSnap.docs.map((doc) => ({
          uid: doc.id,
          displayName: String(doc.data().displayName ?? ""),
          agencyRole: String(doc.data().agencyRole ?? "host"),
          role: String(doc.data().role ?? "user")
        }));
      }
    }
    return {
      canCreate: true,
      canManageMembers: true,
      canManageManagers: true,
      agencies: snapshot.docs.map((doc) => ({
        id: doc.id,
        name: String(doc.data().name ?? ""),
        code: String(doc.data().code ?? ""),
        status: String(doc.data().status ?? "active"),
        ownerUid: String(doc.data().ownerUid ?? "")
      })),
      agency: ownAgency,
      members: ownMembers
    };
  }

  const agencyId = String(user.agencyId ?? "");
  if (!agencyId) {
    return { canCreate: false, canManageMembers: false, canManageManagers: false, agencies: [], agency: null, members: [] };
  }
  const agencySnap = await db.collection("agencies").doc(agencyId).get();
  if (!agencySnap.exists || agencySnap.data()?.status !== "active") {
    return { canCreate: false, canManageMembers: false, agencies: [], agency: null, members: [] };
  }
  const agency = agencySnap.data()!;
  const canManageMembers = agency.ownerUid === uid || user.agencyRole === "manager";
  const memberSnap = await db.collection("users")
    .where("agencyId", "==", agencyId).limit(200).get();
  return {
    canCreate: false,
    canManageMembers,
    canManageManagers: agency.ownerUid === uid,
    agencies: [],
    agency: {
      id: agencySnap.id,
      name: String(agency.name ?? ""),
      code: String(agency.code ?? ""),
      status: String(agency.status ?? "active"),
      ownerUid: String(agency.ownerUid ?? "")
    },
    members: memberSnap.docs.map((doc) => ({
      uid: doc.id,
      displayName: String(doc.data().displayName ?? ""),
      agencyRole: String(doc.data().agencyRole ?? "host"),
      role: String(doc.data().role ?? "user")
    }))
  };
});

export const createAgency = onCall(async (request) => {
  const uid = requireUid(request);
  const user = await requireActiveUser(uid);
  if (!agencyAdminRoles.includes(String(user.role))) {
    throw new HttpsError("permission-denied", "إنشاء الوكالات متاح لصاحب التطبيق وSuper Admin فقط.");
  }
  const name = String(request.data?.name ?? "").trim();
  if (name.length < 2 || name.length > 60) {
    throw new HttpsError("invalid-argument", "اسم الوكالة يجب أن يكون بين حرفين و60 حرفاً.");
  }
  const actorRef = db.collection("users").doc(uid);
  const agencyRef = db.collection("agencies").doc();
  const code = "LVA-" + agencyRef.id.slice(0, 8).toUpperCase();
  await db.runTransaction(async (transaction) => {
    const freshActor = await transaction.get(actorRef);
    if (!freshActor.exists || freshActor.data()?.accountStatus !== "active") {
      throw new HttpsError("permission-denied", "الحساب غير نشط.");
    }
    if (freshActor.data()?.agencyId) {
      throw new HttpsError("already-exists", "حسابك مرتبط بوكالة حالياً.");
    }
    transaction.create(agencyRef, {
      name, code, ownerUid: uid, status: "active",
      createdAt: FieldValue.serverTimestamp(),
      createdBy: uid,
      memberCount: 1
    });
    transaction.update(actorRef, {
      agencyId: agencyRef.id,
      agencyRole: "owner",
      agencyJoinedAt: FieldValue.serverTimestamp()
    });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: "agency_created", actorUid: uid, agencyId: agencyRef.id,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, agencyId: agencyRef.id, code };
});

export const assignAgencyMember = onCall(async (request) => {
  const actorUid = requireUid(request);
  const actor = await requireActiveUser(actorUid);
  const agencyId = String(request.data?.agencyId ?? "").trim();
  const targetUid = String(request.data?.targetUid ?? "").trim();
  const position = String(request.data?.position ?? "host");
  if (!agencyId || !targetUid || targetUid === actorUid ||
      !["host", "manager", "subManager", "moderator"].includes(position)) {
    throw new HttpsError("invalid-argument", "بيانات إضافة العضو غير صالحة.");
  }
  const agencyRef = db.collection("agencies").doc(agencyId);
  const targetRef = db.collection("users").doc(targetUid);
  await db.runTransaction(async (transaction) => {
    const agencySnap = await transaction.get(agencyRef);
    const targetSnap = await transaction.get(targetRef);
    if (!agencySnap.exists || agencySnap.data()?.status !== "active") {
      throw new HttpsError("not-found", "الوكالة غير موجودة أو غير نشطة.");
    }
    const isGlobalAdmin = agencyAdminRoles.includes(String(actor.role));
    const isAgencyOwner = agencySnap.data()?.ownerUid === actorUid;
    const isAgencyManager = actor.agencyId === agencyId && actor.agencyRole === "manager";
    if (!isGlobalAdmin && !isAgencyOwner && !(isAgencyManager && ["host", "moderator"].includes(position))) {
      throw new HttpsError("permission-denied", "ليست لديك صلاحية إضافة هذا العضو.");
    }
    if (!targetSnap.exists || targetSnap.data()?.accountStatus !== "active") {
      throw new HttpsError("not-found", "المستخدم غير موجود أو غير نشط.");
    }
    if (String(targetSnap.data()?.agencyId ?? "") === agencyId) {
      throw new HttpsError("already-exists", "هذا المستخدم عضو في الوكالة بالفعل.");
    }
    if (targetSnap.data()?.agencyId) {
      throw new HttpsError("failed-precondition", "يجب إزالة المستخدم من وكالته الحالية أولاً.");
    }
    transaction.update(targetRef, {
      agencyId,
      agencyRole: position,
      agencyJoinedAt: FieldValue.serverTimestamp(),
      agencyAddedBy: actorUid
    });
    transaction.update(agencyRef, { memberCount: FieldValue.increment(1) });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: "agency_member_assigned", actorUid, targetUid, agencyId, position,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true };
});


export const setRoomSpeaker = onCall(async (request) => {
  const actorUid = requireUid(request);
  const actor = await requireActiveUser(actorUid);
  const roomId = String(request.data?.roomId ?? "").trim();
  const targetUid = String(request.data?.targetUid ?? "").trim();
  const enabled = request.data?.enabled;
  if (!roomId || !targetUid || typeof enabled !== "boolean") {
    throw new HttpsError("invalid-argument", "بيانات مقعد المتحدث غير صالحة.");
  }
  const roomRef = db.collection("rooms").doc(roomId);
  const targetRef = db.collection("users").doc(targetUid);
  await db.runTransaction(async (transaction) => {
    const roomSnap = await transaction.get(roomRef);
    const targetSnap = await transaction.get(targetRef);
    if (!roomSnap.exists || roomSnap.data()?.status !== "open") {
      throw new HttpsError("not-found", "الغرفة غير موجودة أو مغلقة.");
    }
    const room = roomSnap.data()!;
    const isHost = room.hostUid === actorUid;
    const isGlobalAdmin = ["owner", "superAdmin"].includes(String(actor.role));
    if (!isHost && !isGlobalAdmin) {
      throw new HttpsError("permission-denied", "إدارة مقاعد المتحدثين متاحة لمضيف الغرفة والإدارة العليا فقط.");
    }
    if (!targetSnap.exists || targetSnap.data()?.accountStatus !== "active") {
      throw new HttpsError("not-found", "المستخدم غير موجود أو غير نشط.");
    }
    if (targetUid === String(room.hostUid) && !enabled) {
      throw new HttpsError("failed-precondition", "لا يمكن إزالة مقعد مضيف الغرفة.");
    }
    const currentSpeakers = Array.isArray(room.speakers)
      ? room.speakers.map((value: unknown) => String(value))
      : [];
    const micCapacity = Number(room.micCapacity ?? 12);
    if (enabled && !currentSpeakers.includes(targetUid) && currentSpeakers.length >= micCapacity) {
      throw new HttpsError("resource-exhausted", `اكتملت مقاعد المتحدثين (${micCapacity}) في هذه الغرفة.`);
    }
    transaction.update(roomRef, {
      speakers: enabled
        ? FieldValue.arrayUnion(targetUid)
        : FieldValue.arrayRemove(targetUid),
      updatedAt: FieldValue.serverTimestamp()
    });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: enabled ? "room_speaker_granted" : "room_speaker_revoked",
      actorUid, targetUid, roomId,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true, enabled };
});


const lavoraGiftCatalog = [
  { id: "rose", name: "وردة", coins: 10, emoji: "🌹" },
  { id: "heart", name: "قلب", coins: 50, emoji: "❤️" },
  { id: "coffee", name: "قهوة", coins: 80, emoji: "☕" },
  { id: "chocolate", name: "شوكولا", coins: 120, emoji: "🍫" },
  { id: "teddy", name: "دبدوب", coins: 250, emoji: "🧸" },
  { id: "crown", name: "تاج", coins: 500, emoji: "👑" },
  { id: "diamond", name: "ماسة", coins: 1000, emoji: "💎" },
  { id: "lucky_bag", name: "كيس حظ", coins: 300, emoji: "🎁" },
  { id: "rocket", name: "صاروخ", coins: 2500, emoji: "🚀" }
];

export const getGiftCatalog = onCall(async (request) => {
  const uid = requireUid(request);
  await requireActiveUser(uid);
  return { gifts: lavoraGiftCatalog };
});

export const getWalletSummary = onCall(async (request) => {
  const uid = requireUid(request);
  await requireActiveUser(uid);
  const walletSnap = await db.collection("wallets").doc(uid).get();
  const ledgerSnap = await db.collection("walletTransactions")
    .where("uid", "==", uid)
    .orderBy("createdAt", "desc")
    .limit(25)
    .get();
  const wallet = walletSnap.data() ?? {};
  return {
    coins: Number(wallet.coins ?? 0),
    diamonds: Number(wallet.diamonds ?? 0),
    hostEarningsCoins: Number(wallet.hostEarningsCoins ?? 0),
    agencyCommissions: Number(wallet.agencyCommissions ?? 0),
    transactions: ledgerSnap.docs.map((doc) => {
      const data = doc.data();
      const createdAt = data.createdAt;
      return {
        id: doc.id,
        type: String(data.type ?? ""),
        description: String(data.description ?? ""),
        coinsDelta: Number(data.coinsDelta ?? 0),
        earningsDelta: Number(data.earningsDelta ?? 0),
        createdAt: createdAt && typeof createdAt.toDate === "function"
          ? createdAt.toDate().toISOString() : null
      };
    })
  };
});

export const sendRoomGift = onCall(async (request) => {
  const senderUid = requireUid(request);
  await requireActiveUser(senderUid);
  const roomId = String(request.data?.roomId ?? "").trim();
  const giftId = String(request.data?.giftId ?? "").trim();
  const requestId = String(request.data?.requestId ?? "").trim();
  if (!roomId || !requestId || !/^[A-Za-z0-9_-]{8,100}$/.test(requestId)) {
    throw new HttpsError("invalid-argument", "بيانات إرسال الهدية غير صالحة.");
  }
  const gift = lavoraGiftCatalog.find((item) => item.id === giftId);
  if (!gift) throw new HttpsError("not-found", "هذه الهدية غير متاحة.");

  const roomRef = db.collection("rooms").doc(roomId);
  const senderWalletRef = db.collection("wallets").doc(senderUid);
  const requestRef = db.collection("giftRequests").doc(senderUid + "_" + requestId);

  const result = await db.runTransaction(async (transaction) => {
    const roomSnap = await transaction.get(roomRef);
    const senderWalletSnap = await transaction.get(senderWalletRef);
    const requestSnap = await transaction.get(requestRef);
    if (requestSnap.exists) {
      return { success: true, duplicate: true, giftName: gift.name };
    }
    if (!roomSnap.exists || roomSnap.data()?.status !== "open") {
      throw new HttpsError("not-found", "الغرفة غير موجودة أو مغلقة.");
    }
    const recipientUid = String(roomSnap.data()?.hostUid ?? "");
    if (!recipientUid || recipientUid === senderUid) {
      throw new HttpsError("failed-precondition", "لا يمكنك إرسال هدية إلى نفسك.");
    }
    const recipientWalletRef = db.collection("wallets").doc(recipientUid);
    const recipientUserRef = db.collection("users").doc(recipientUid);
    const recipientUserSnap = await transaction.get(recipientUserRef);
    const recipientWalletSnap = await transaction.get(recipientWalletRef);
    if (!recipientUserSnap.exists || recipientUserSnap.data()?.accountStatus !== "active") {
      throw new HttpsError("failed-precondition", "مضيف الغرفة غير نشط.");
    }
    const currentCoins = Number(senderWalletSnap.data()?.coins ?? 0);
    if (currentCoins < gift.coins) {
      throw new HttpsError("failed-precondition", "رصيدك من الكوينز غير كافٍ لإرسال هذه الهدية.");
    }
    const eventRef = db.collection("giftEvents").doc();
    const senderLedgerRef = db.collection("walletTransactions").doc();
    const recipientLedgerRef = db.collection("walletTransactions").doc();

    transaction.set(senderWalletRef, {
      uid: senderUid,
      coins: FieldValue.increment(-gift.coins),
      updatedAt: FieldValue.serverTimestamp()
    }, { merge: true });
    transaction.set(recipientWalletRef, {
      uid: recipientUid,
      hostEarningsCoins: FieldValue.increment(gift.coins),
      updatedAt: FieldValue.serverTimestamp()
    }, { merge: true });
    transaction.create(eventRef, {
      roomId, senderUid, recipientUid, giftId: gift.id,
      giftName: gift.name, coins: gift.coins,
      createdAt: FieldValue.serverTimestamp()
    });
    transaction.create(senderLedgerRef, {
      uid: senderUid, type: "gift_sent",
      description: "إرسال " + gift.name,
      coinsDelta: -gift.coins, earningsDelta: 0,
      eventId: eventRef.id, createdAt: FieldValue.serverTimestamp()
    });
    transaction.create(recipientLedgerRef, {
      uid: recipientUid, type: "gift_received",
      description: "استلام " + gift.name,
      coinsDelta: 0, earningsDelta: gift.coins,
      eventId: eventRef.id, createdAt: FieldValue.serverTimestamp()
    });
    transaction.create(requestRef, {
      senderUid, roomId, eventId: eventRef.id,
      createdAt: FieldValue.serverTimestamp()
    });
    transaction.update(roomRef, {
      giftCount: FieldValue.increment(1),
      giftCoinsTotal: FieldValue.increment(gift.coins),
      updatedAt: FieldValue.serverTimestamp()
    });
    return { success: true, duplicate: false, giftName: gift.name, coinsSpent: gift.coins };
  });
  return result;
});


export const removeAgencyMember = onCall(async (request) => {
  const actorUid = requireUid(request);
  const actor = await requireActiveUser(actorUid);
  const agencyId = String(request.data?.agencyId ?? "").trim();
  const targetUid = String(request.data?.targetUid ?? "").trim();
  if (!agencyId || !targetUid || targetUid === actorUid) {
    throw new HttpsError("invalid-argument", "بيانات إزالة العضو غير صالحة.");
  }
  const agencyRef = db.collection("agencies").doc(agencyId);
  const targetRef = db.collection("users").doc(targetUid);
  await db.runTransaction(async (transaction) => {
    const agencySnap = await transaction.get(agencyRef);
    const targetSnap = await transaction.get(targetRef);
    if (!agencySnap.exists || !targetSnap.exists ||
        String(targetSnap.data()?.agencyId ?? "") !== agencyId) {
      throw new HttpsError("not-found", "العضو غير موجود في هذه الوكالة.");
    }
    const agency = agencySnap.data()!;
    const target = targetSnap.data()!;
    const actorIsGlobalAdmin = agencyAdminRoles.includes(String(actor.role));
    const actorIsOwner = agency.ownerUid === actorUid;
    const actorIsManager = actor.agencyId === agencyId && actor.agencyRole === "manager";
    if (!actorIsGlobalAdmin && !actorIsOwner &&
        !(actorIsManager && ["host", "moderator"].includes(String(target.agencyRole)))) {
      throw new HttpsError("permission-denied", "ليست لديك صلاحية إزالة هذا العضو.");
    }
    if (targetUid === String(agency.ownerUid ?? "")) {
      throw new HttpsError("failed-precondition", "لا يمكن إزالة مالك الوكالة.");
    }
    transaction.update(targetRef, {
      agencyId: FieldValue.delete(),
      agencyRole: FieldValue.delete(),
      agencyJoinedAt: FieldValue.delete(),
      agencyAddedBy: FieldValue.delete()
    });
    transaction.update(agencyRef, {
      memberCount: FieldValue.increment(-1),
      updatedAt: FieldValue.serverTimestamp()
    });
    const auditRef = db.collection("adminAuditLogs").doc();
    transaction.create(auditRef, {
      action: "agency_member_removed", actorUid, targetUid, agencyId,
      createdAt: FieldValue.serverTimestamp()
    });
  });
  return { success: true };
});
