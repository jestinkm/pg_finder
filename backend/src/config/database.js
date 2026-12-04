const mongoose = require('mongoose');
const { env } = require('./env');

const READY_STATE_MAP = Object.freeze({
  0: 'disconnected',
  1: 'connected',
  2: 'connecting',
  3: 'disconnecting',
});

let listenersRegistered = false;

const registerConnectionListeners = () => {
  if (listenersRegistered) {
    return;
  }

  mongoose.connection.on('connected', () => {
    const { host, port, name } = mongoose.connection;
    console.info(`[Database] MongoDB connected successfully -> ${host}:${port}/${name}`);
  });

  mongoose.connection.on('error', (error) => {
    console.error(`[Database] MongoDB connection error: ${error.message}`);
  });

  mongoose.connection.on('disconnected', () => {
    console.warn('[Database] MongoDB disconnected');
  });

  listenersRegistered = true;
};

/**
 * Connects to MongoDB via Mongoose using MONGO_URI from .env.
 * Does not create collections or alter existing databases.
 */
const connectDatabase = async () => {
  registerConnectionListeners();

  try {
    const connection = await mongoose.connect(env.mongoUri, {
      serverSelectionTimeoutMS: 5000,
      connectTimeoutMS: 5000,
      autoCreate: false,
    });

    return connection;
  } catch (error) {
    console.error(`[Database] Failed to connect to MongoDB: ${error.message}`);
    throw error;
  }
};

/**
 * Closes the active Mongoose connection gracefully.
 */
const disconnectDatabase = async () => {
  if (mongoose.connection.readyState !== 0) {
    await mongoose.connection.close();
  }
};

/**
 * Returns the current MongoDB connection status and metadata.
 */
const getDatabaseStatus = () => {
  const stateCode = mongoose.connection.readyState;
  return {
    status: READY_STATE_MAP[stateCode] || 'unknown',
    readyState: stateCode,
    isConnected: stateCode === 1,
    host: mongoose.connection.host || null,
    port: mongoose.connection.port || null,
    name: mongoose.connection.name || null,
  };
};

module.exports = {
  connectDatabase,
  disconnectDatabase,
  getDatabaseStatus,
};

