/**
 * Standardized REST API success response payload.
 */
class ApiResponse {
  constructor({ statusCode = 200, message = 'Success', data = null }) {
    this.success = statusCode < 400;
    this.statusCode = statusCode;
    this.message = message;
    this.data = data;
    this.timestamp = new Date().toISOString();
  }

  static ok(res, { message = 'Success', data = null, statusCode = 200 } = {}) {
    return res.status(statusCode).json(
      new ApiResponse({ statusCode, message, data })
    );
  }
}

module.exports = ApiResponse;

