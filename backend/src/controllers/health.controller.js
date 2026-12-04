const ApiResponse = require('../utils/ApiResponse');
const healthService = require('../services/health.service');

/**
 * GET /api/health
 * Returns Express server and MongoDB connection status.
 */
const getHealthStatus = (_req, res) => {
  const report = healthService.getHealthReport();
  const isHealthy = report.database.isConnected;

  return ApiResponse.ok(res, {
    statusCode: isHealthy ? 200 : 503,
    message: isHealthy
      ? 'Server is running and MongoDB is connected'
      : 'Server is running but MongoDB is disconnected',
    data: report,
  });
};

module.exports = {
  getHealthStatus,
};
