const http = require('http');
const { env, validateEnv } = require('./config/env');
const { connectDatabase, disconnectDatabase } = require('./config/database');
const { initFirebaseAdmin } = require('./config/firebase');
const {
  startDailyQuoteScheduler,
  stopDailyQuoteScheduler,
} = require('./services/dailyQuoteScheduler');
const { initSocketServer } = require('./services/socketService');
const createApp = require('./app');

let server;

const shutdown = async (signal) => {
  console.info(`[Server] Received ${signal}. Closing server gracefully...`);
  stopDailyQuoteScheduler();

  if (server) {
    await new Promise((resolve) => {
      server.close(() => resolve());
    });
  }

  await disconnectDatabase();
  console.info('[Server] Shutdown complete.');
  process.exit(0);
};

const startServer = async () => {
  try {
    validateEnv();

    // Connect to MongoDB before initializing and starting the Express server
    await connectDatabase();
    initFirebaseAdmin();

    const app = createApp();
    server = http.createServer(app);
    initSocketServer(server);

    server.listen(env.port, () => {
      console.info(
        `[Server] PG Finder API running in ${env.nodeEnv} mode on http://localhost:${env.port}${env.apiPrefix}`
      );
      startDailyQuoteScheduler();
    });
  } catch (error) {
    console.error('[Server] Startup aborted:', error.message);
    process.exit(1);
  }
};

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('unhandledRejection', (reason) => {
  console.error('[Server] Unhandled promise rejection:', reason);
});

startServer();
