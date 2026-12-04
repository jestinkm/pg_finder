const express = require('express');
const healthRoutes = require('./health.routes');
const authRoutes = require('./authRoutes');
const pgRoutes = require('./pgRoutes');
const favouriteRoutes = require('./favouriteRoutes');
const notificationRoutes = require('./notificationRoutes');
const recommendationRoutes = require('./recommendationRoutes');
const reviewRoutes = require('./reviewRoutes');
const bookingRoutes = require('./bookingRoutes');
const chatRoutes = require('./chatRoutes');

const router = express.Router();

router.use('/health', healthRoutes);
router.use('/auth', authRoutes);
router.use('/pgs', pgRoutes);
router.use('/favourites', favouriteRoutes);
router.use('/notifications', notificationRoutes);
router.use('/recommendations', recommendationRoutes);
router.use('/reviews', reviewRoutes);
router.use('/bookings', bookingRoutes);
router.use('/chat', chatRoutes);

module.exports = router;
