const admin = require("firebase-admin");
const crypto = require("node:crypto");
const {onDocumentCreated, onDocumentWritten} = require("firebase-functions/v2/firestore");

admin.initializeApp();

const db = admin.firestore();
const messaging = admin.messaging();

async function profileName(userId, fallback) {
  const profile = await db.collection("profiles").doc(userId).get();
  return profile.exists ? profile.get("displayName") || fallback : fallback;
}

async function createNotification({
  recipientId,
  type,
  actorId,
  actorName,
  title,
  body,
  eventId,
  mediaId,
  mediaTitle,
  mediaKind,
  mediaPosterUrl,
  mediaYear,
  mediaScore,
  targetId,
}) {
  if (!recipientId || !actorId || recipientId === actorId) return;

  const eventKey = crypto.createHash("sha256").update(eventId).digest("hex");
  const notificationId = `${type}_${eventKey}`;
  const reference = db.collection("users").doc(recipientId)
      .collection("notifications").doc(notificationId);
  try {
    await reference.create({
      type,
      actorId,
      actorName,
      title,
      body,
      mediaId: mediaId || "",
      mediaTitle: mediaTitle || "",
      mediaKind: mediaKind || "",
      mediaPosterUrl: mediaPosterUrl || "",
      ...(mediaYear ? {mediaYear} : {}),
      ...(mediaScore ? {mediaScore} : {}),
      targetId: targetId || "",
      isRead: false,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  } catch (error) {
    if (error.code === 6 || error.code === "already-exists") return;
    throw error;
  }

  const settings = await db.collection("users").doc(recipientId)
      .collection("notificationSettings").doc("preferences").get();
  const enabled = settings.exists ? settings.get(type === "review_like" ?
    "reviewLikes" :
    type === "follow_request" || type === "follow_accepted" ? "follows" :
    type === "reply" ? "replies" : "recommendations") !== false : true;
  if (!enabled) return;

  const tokensSnapshot = await db.collection("users").doc(recipientId)
      .collection("fcmTokens").get();
  const tokenDocuments = tokensSnapshot.docs.filter((document) =>
    typeof document.get("token") === "string" && document.get("token").length > 0);
  if (tokenDocuments.length === 0) return;

  const response = await messaging.sendEachForMulticast({
    tokens: tokenDocuments.map((document) => document.get("token")),
    notification: {title, body},
    data: {
      notificationId,
      type,
      actorId,
      mediaId: mediaId || "",
      mediaTitle: mediaTitle || "",
      mediaKind: mediaKind || "",
      mediaPosterUrl: mediaPosterUrl || "",
      mediaYear: mediaYear ? String(mediaYear) : "",
      mediaScore: mediaScore ? String(mediaScore) : "",
      targetId: targetId || "",
    },
    android: {priority: "high"},
    apns: {payload: {aps: {sound: "default"}}},
  });

  const invalidTokenCodes = new Set([
    "messaging/invalid-registration-token",
    "messaging/registration-token-not-registered",
  ]);
  const removals = [];
  response.responses.forEach((result, index) => {
    if (!result.success && invalidTokenCodes.has(result.error.code)) {
      removals.push(tokenDocuments[index].ref.delete());
    }
  });
  await Promise.all(removals);
}

exports.onFollowActivity = onDocumentWritten(
    "users/{followedId}/followers/{followerId}",
    async (event) => {
      const before = event.data.before;
      const after = event.data.after;
      if (!after.exists) return;
      const relation = after.data();
      const previousState = before.exists ? before.get("state") : null;
      const currentState = relation.state;
      let recipientId;
      let type;
      let title;
      let body;
      if (!before.exists && currentState === "pending") {
        recipientId = event.params.followedId;
        type = "follow_request";
        title = "New follow request";
        const actorName = await profileName(
            event.params.followerId, "A TrackHub member");
        body = `${actorName} requested to follow you.`;
      } else if (previousState === "pending" && currentState === "accepted") {
        recipientId = event.params.followerId;
        type = "follow_accepted";
        title = "Follow request accepted";
        const actorName = await profileName(
            event.params.followedId, "A TrackHub member");
        body = `${actorName} accepted your follow request.`;
      } else {
        return;
      }
      const actorId = recipientId === event.params.followedId ?
        event.params.followerId : event.params.followedId;
      const actorName = await profileName(actorId, "A TrackHub member");
      await createNotification({
        recipientId,
        type,
        actorId,
        actorName,
        title,
        body,
        eventId: event.id,
      });
    });

exports.onDiscussionReply = onDocumentCreated(
    "threads/{threadId}/replies/{replyId}",
    async (event) => {
      const reply = event.data.data();
      const threadSnapshot = await db.collection("threads")
          .doc(event.params.threadId).get();
      if (!threadSnapshot.exists) return;
      const thread = threadSnapshot.data();
      const actorId = reply.authorId;
      await createNotification({
        recipientId: thread.authorId,
        type: "reply",
        actorId,
        actorName: reply.authorName || await profileName(actorId, "A TrackHub member"),
        title: "New discussion reply",
        body: `${reply.authorName || "Someone"} replied to "${thread.title}".`,
        eventId: event.id,
        mediaId: thread.mediaId,
        mediaTitle: thread.mediaTitle,
        mediaKind: thread.mediaKind,
        targetId: event.params.threadId,
      });
    });

exports.onReviewLike = onDocumentWritten(
    "reactions/{reactionId}",
    async (event) => {
      const before = event.data.before;
      const after = event.data.after;
      if (!after.exists || after.get("targetType") !== "review" ||
          after.get("vote") !== 1 ||
          (before.exists && before.get("vote") === 1)) return;

      const reaction = after.data();
      const reviewSnapshot = await db.collection("reviews")
          .doc(reaction.targetId).get();
      if (!reviewSnapshot.exists) return;
      const review = reviewSnapshot.data();
      const actorName = await profileName(reaction.userId, "A TrackHub member");
      const media = await db.collection("users").doc(review.authorId)
          .collection("library").doc(reaction.mediaId).get();
      const mediaTitle = media.exists ? media.get("title") : "";
      await createNotification({
        recipientId: review.authorId,
        type: "review_like",
        actorId: reaction.userId,
        actorName,
        title: "Your review was liked",
        body: `${actorName} liked your review${mediaTitle ? ` of ${mediaTitle}` : ""}.`,
        eventId: event.id,
        mediaId: reaction.mediaId,
        mediaTitle,
        targetId: reaction.targetId,
      });
    });

exports.onRecommendation = onDocumentCreated(
    "recommendations/{recommendationId}",
    async (event) => {
      const recommendation = event.data.data();
      await createNotification({
        recipientId: recommendation.recipientId,
        type: "recommendation",
        actorId: recommendation.senderId,
        actorName: recommendation.senderName,
        title: "A friend recommended a title",
        body: `${recommendation.senderName} recommended ${recommendation.mediaTitle}.`,
        eventId: event.id,
        mediaId: recommendation.mediaId,
        mediaTitle: recommendation.mediaTitle,
        mediaKind: recommendation.mediaKind,
        mediaPosterUrl: recommendation.mediaPosterUrl,
        mediaYear: recommendation.mediaYear,
        mediaScore: recommendation.mediaScore,
      });
    });
