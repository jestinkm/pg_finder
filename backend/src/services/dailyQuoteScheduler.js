const cron = require('node-cron');
const { env } = require('../config/env');
const { ROLES } = require('../constants/roles');
const DailyNotificationLog = require('../models/DailyNotificationLog');
const Notification = require('../models/Notification');
const Quote = require('../models/Quote');
const User = require('../models/User');
const fcmService = require('./fcmService');

const DEFAULT_QUOTES = [
  {
    text: 'Believe in yourself. Every small step takes you closer to success.',
    author: 'PG Finder',
    category: 'Motivation',
  },
  {
    text: 'Every new place is a fresh chapter—make today count.',
    author: 'PG Finder',
    category: 'Growth',
  },
  {
    text: 'Small consistent steps every day build extraordinary futures.',
    author: 'PG Finder',
    category: 'Consistency',
  },
  {
    text: 'Focus on progress, not perfection. You are closer than yesterday.',
    author: 'PG Finder',
    category: 'Focus',
  },
  {
    text: 'A comfortable space fuels a focused mind. Keep moving forward.',
    author: 'PG Finder',
    category: 'Wellbeing',
  },
  {
    text: 'Believe in your preparation and trust your journey.',
    author: 'PG Finder',
    category: 'Resilience',
  },
];

let scheduledTask = null;
let isJobRunning = false;

/**
 * Returns YYYY-MM-DD in Asia/Kolkata timezone.
 */
const getKolkataDateKey = (date = new Date()) => {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: env.dailyQuoteTimezone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(date);
};

const ensureSeedQuotes = async () => {
  const count = await Quote.countDocuments();
  if (count === 0) {
    await Quote.insertMany(DEFAULT_QUOTES);
  }
};

/**
 * Picks an active quote from MongoDB and dispatches the daily motivational
 * notification once per Asia/Kolkata calendar date.
 */
const triggerDailyQuoteNotification = async (date = new Date()) => {
  const dateKey = getKolkataDateKey(date);

  if (isJobRunning) {
    return {
      skipped: true,
      reason: 'Daily quote dispatch is already in progress',
      dateKey,
    };
  }

  isJobRunning = true;
  try {
    // Prevent duplicate daily notifications for the same IST date
    const alreadySent = await DailyNotificationLog.exists({ dateKey });
    if (alreadySent) {
      return {
        skipped: true,
        reason: 'Daily quote already sent for this Asia/Kolkata date',
        dateKey,
      };
    }

    await ensureSeedQuotes();

    const quote = await Quote.findOne({ isActive: true }).sort({
      lastSentDateKey: 1,
      createdAt: 1,
    });

    if (!quote) {
      return {
        skipped: true,
        reason: 'No active quotes found in MongoDB',
        dateKey,
      };
    }

    // Reserve the unique dateKey before dispatching to prevent race duplicates
    try {
      await DailyNotificationLog.create({
        dateKey,
        quote: quote._id,
        recipientCount: 0,
      });
    } catch (error) {
      if (error && error.code === 11000) {
        return {
          skipped: true,
          reason: 'Daily quote already dispatched for this date',
          dateKey,
        };
      }
      throw error;
    }

    try {
      const subscribedUsers = await User.find({
        role: { $in: [ROLES.USER, ROLES.OWNER] },
        dailyQuoteEnabled: { $ne: false },
      }).select('_id');

      const title = 'Daily Motivation 🌟';
      const body = quote.author
        ? `${quote.text} — ${quote.author}`
        : quote.text;
      const data = {
        type: 'daily_quote',
        quoteId: quote._id.toString(),
        dateKey,
        quoteText: quote.text,
        author: quote.author || '',
        category: quote.category || '',
      };

      if (subscribedUsers.length > 0) {
        const userIds = subscribedUsers.map((u) => u._id);

        await Notification.insertMany(
          userIds.map((userId) => ({
            user: userId,
            title,
            body,
            type: 'daily_quote',
            data,
          }))
        );

        await fcmService.sendToUsers(userIds, { title, body, data });
      }

      await Promise.all([
        Quote.findByIdAndUpdate(quote._id, { lastSentDateKey: dateKey }),
        DailyNotificationLog.findOneAndUpdate(
          { dateKey },
          { recipientCount: subscribedUsers.length }
        ),
      ]);

      return {
        skipped: false,
        dateKey,
        quoteId: quote._id.toString(),
        recipientCount: subscribedUsers.length,
      };
    } catch (dispatchError) {
      // Release date reservation if persistence failed before dispatch completed
      await DailyNotificationLog.deleteOne({ dateKey, recipientCount: 0 }).catch(
        () => {}
      );
      throw dispatchError;
    }
  } finally {
    isJobRunning = false;
  }
};

const startDailyQuoteScheduler = () => {
  if (!env.enableSchedulers) {
    console.info('[Scheduler] Daily quote scheduler disabled via ENABLE_SCHEDULERS');
    return null;
  }

  if (scheduledTask) {
    return scheduledTask;
  }

  if (!cron.validate(env.dailyQuoteCron)) {
    console.error(`[Scheduler] Invalid cron expression: ${env.dailyQuoteCron}`);
    return null;
  }

  scheduledTask = cron.schedule(
    env.dailyQuoteCron,
    () => {
      triggerDailyQuoteNotification().catch((err) => {
        console.error('[Scheduler] Daily quote job error:', err.message);
      });
    },
    {
      timezone: env.dailyQuoteTimezone,
    }
  );

  console.info(
    `[Scheduler] Daily motivational quote scheduled (${env.dailyQuoteCron} ${env.dailyQuoteTimezone})`
  );
  return scheduledTask;
};

const stopDailyQuoteScheduler = () => {
  if (scheduledTask) {
    scheduledTask.stop();
    scheduledTask = null;
  }
};

module.exports = {
  getKolkataDateKey,
  ensureSeedQuotes,
  triggerDailyQuoteNotification,
  startDailyQuoteScheduler,
  stopDailyQuoteScheduler,
};

