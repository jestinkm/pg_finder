const { env } = require('../config/env');
const { getDatabaseStatus } = require('../config/database');

/**
 * Aggregates Express server and MongoDB connection status.
 */
const getHealthReport = () => {
  const database = getDatabaseStatus();

  return {
    status: database.isConnected ? 'ok' : 'degraded',
    server: {
      status: 'running',
      service: 'pg-finder-api',
      environment: env.nodeEnv,
      uptimeSeconds: Math.floor(process.uptime()),
    },
    database,
    timestamp: new Date().toISOString(),
  };
};

module.exports = {
  getHealthReport,
};
