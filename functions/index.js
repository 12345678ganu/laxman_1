const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

admin.initializeApp();

const db = admin.firestore();

function stringData(data) {
  const out = {};
  for (const [key, value] of Object.entries(data || {})) {
    if (value === undefined || value === null) continue;
    out[key] = String(value);
  }
  return out;
}

function uniqueTokens(userData) {
  const tokens = new Set();
  if (typeof userData.fcmToken === "string" && userData.fcmToken.length > 0) {
    tokens.add(userData.fcmToken);
  }
  if (Array.isArray(userData.fcmTokens)) {
    for (const token of userData.fcmTokens) {
      if (typeof token === "string" && token.length > 0) tokens.add(token);
    }
  }
  return Array.from(tokens);
}

exports.sendNotificationRequest = onDocumentCreated(
  "notification_requests/{requestId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const request = snap.data() || {};
    const recipientEmail = String(request.recipientEmail || "").trim();
    const title = String(request.title || "Agri Market");
    const body = String(request.body || "You have a new update.");

    if (!recipientEmail) {
      await snap.ref.update({
        status: "failed",
        error: "Missing recipientEmail",
        processedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return;
    }

    const userSnap = await db.collection("users").doc(recipientEmail).get();
    const userData = userSnap.data() || {};
    const tokens = uniqueTokens(userData);

    if (tokens.length === 0) {
      await snap.ref.update({
        status: "failed",
        error: "Recipient has no FCM token",
        processedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return;
    }

    const payloadData = stringData({
      ...(request.data || {}),
      notificationRequestId: event.params.requestId,
      recipientEmail,
      title,
      body,
    });

    const response = await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {title, body},
      data: payloadData,
      android: {
        priority: "high",
        notification: {
          channelId: "order_alerts",
          sound: "default",
          priority: "high",
        },
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
            badge: 1,
          },
        },
      },
    });

    const invalidTokens = [];
    response.responses.forEach((item, index) => {
      const code = item.error && item.error.code;
      if (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      ) {
        invalidTokens.push(tokens[index]);
      }
    });

    if (invalidTokens.length > 0) {
      await db.collection("users").doc(recipientEmail).set(
        {
          fcmTokens: admin.firestore.FieldValue.arrayRemove(...invalidTokens),
        },
        {merge: true},
      );
    }

    await snap.ref.update({
      status: response.failureCount === tokens.length ? "failed" : "sent",
      successCount: response.successCount,
      failureCount: response.failureCount,
      processedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    logger.info("Notification request processed", {
      requestId: event.params.requestId,
      recipientEmail,
      successCount: response.successCount,
      failureCount: response.failureCount,
    });
  },
);
