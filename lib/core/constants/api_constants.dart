class ApiConstants {
  ApiConstants._();

  // Supabase - replace with actual values from Supabase project settings
  static const String supabaseUrl = 'https://bmrkjcxffduqdjonxvqg.supabase.co';
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJtcmtqY3hmZmR1cWRqb254dnFnIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODE3NzA2MDcsImV4cCI6MjA5NzM0NjYwN30.VjQIcK-DEr1XekBejrSxjB0AXbn9c48yyNEyb45p2K0';

  // Supabase tables
  static const String usersTable = 'users';
  static const String categoriesTable = 'categories';
  static const String coursesTable = 'courses';
  static const String lessonsTable = 'lessons';
  static const String enrollmentsTable = 'enrollments';
  static const String progressTable = 'lesson_progress';
  static const String quizzesTable = 'quizzes';
  static const String quizQuestionsTable = 'quiz_questions';
  static const String quizAttemptsTable = 'quiz_attempts';
  static const String courseResourcesTable = 'course_resources';
  static const String certificatesTable = 'certificates';
  static const String notificationsTable = 'notifications';

  // APITxT SMS OTP gateway (https://apitxt.com)
  // NOTE: this key is shipped in the client for now. Before production, move the
  // OTP send call behind a Supabase Edge Function so the key stays server-side.
  static const String apiTxtSendOtpUrl = 'https://apitxt.com/api/sendOTP';
  static const String apiTxtAuthKey = '36esUFj1WcEaJR1UWUqQUjXKaJ77RqyV8tjd3z_5mnY';

  // Supabase Edge Functions
  static const String edgeFunctionsBase =
      'https://bmrkjcxffduqdjonxvqg.supabase.co/functions/v1';
  static const String createOrderFn = '$edgeFunctionsBase/create-order';
  static const String verifyPaymentFn = '$edgeFunctionsBase/verify-payment';
  static const String popularCoursesFn = '$edgeFunctionsBase/popular-courses';

  // Storage bucket for the home-screen "Popular Courses" showcase videos.
  static const String popularCourseVideosBucket = 'popular-course-videos';

  // Razorpay publishable Key ID (safe to ship). Set this to your real
  // `rzp_test_...` / `rzp_live_...` id. The Key SECRET stays only in the
  // edge-function secrets, never in the app.
  // Test key id below; override with --dart-define=RAZORPAY_KEY_ID=rzp_live_...
  // for release. The client normally uses the `key_id` returned by create-order,
  // so this is only a fallback.
  static const String razorpayKeyId = String.fromEnvironment(
    'RAZORPAY_KEY_ID',
    defaultValue: 'rzp_test_TV6V6I0JzKFq5w',
  );

  // Supabase storage buckets
  static const String courseImagesBucket = 'course-images';
  // Class-module videos: public bucket, keyed as modules/<module-id>.mp4
  // (matches public.lessons.video_url from the LMS sync).
  static const String lessonVideosBucket = 'lesson-videos';
  static const String lessonPdfsBucket = 'lesson-pdfs';
  static const String profileImagesBucket = 'profile-images';
  static const String certificatesBucket = 'certificates';
}
