const path = require('path');
const express = require('express');
const cors = require('cors');
const { env } = require('./config/env');
const apiRoutes = require('./routes');
const ApiResponse = require('./utils/ApiResponse');
const { notFoundHandler, errorHandler } = require('./middleware/error.middleware');

const createApp = () => {
  const app = express();

  app.disable('x-powered-by');

  app.use(
    cors({
      origin: env.corsOrigin,
      credentials: env.corsOrigin !== '*',
    })
  );

  app.use(express.json({ limit: '1mb' }));
  app.use(express.urlencoded({ extended: true, limit: '1mb' }));
  app.use('/uploads', express.static(path.resolve(__dirname, '../uploads')));

  app.get('/', (_req, res) => {
    return ApiResponse.ok(res, {
      message: 'PG Finder REST API Server',
      data: {
        apiPrefix: env.apiPrefix,
        healthEndpoint: `${env.apiPrefix}/health`,
      },
    });
  });

  app.use(env.apiPrefix, apiRoutes);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
};

module.exports = createApp;

