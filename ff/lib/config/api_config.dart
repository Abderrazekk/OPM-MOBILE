class ApiConfig {
  // Replace with your actual backend URL
  static const String baseUrl = 'http://localhost:3000/api';
  
  // Socket.io configuration
  static const String socketUrl = 'http://localhost:3000';
  
  // API endpoints
  static const String notificationsEndpoint = '/notification';
  static const String ticketsEndpoint = '/tickets';
  static const String authEndpoint = '/auth';
} 