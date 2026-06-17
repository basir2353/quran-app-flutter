import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/navigation/app_route_observer.dart';
import 'package:quran_app/features/auth/presentation/screens/auth_gate_screen.dart';
import 'package:quran_app/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:quran_app/features/auth/presentation/screens/login_screen.dart';
import 'package:quran_app/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:quran_app/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:quran_app/features/kyc/presentation/screens/kyc_status_screen.dart';
import 'package:quran_app/features/kyc/presentation/screens/kyc_upload_screen.dart';
import 'package:quran_app/features/profile/presentation/screens/profile_completion_screen.dart';
import 'package:quran_app/presentation/screens/about/about_screen.dart';
import 'package:quran_app/presentation/screens/audio/audio_player_screen.dart';
import 'package:quran_app/presentation/screens/bookmarks/bookmarks_screen.dart';
import 'package:quran_app/presentation/screens/duas/dua_category_screen.dart';
import 'package:quran_app/presentation/screens/duas/duas_list_screen.dart';
import 'package:quran_app/presentation/screens/khatmah/khatmah_screen.dart';
import 'package:quran_app/presentation/screens/khatmah/khatmah_setup_screen.dart';
import 'package:quran_app/presentation/screens/khatmah/khatmah_reminder_screen.dart';
import 'package:quran_app/presentation/screens/khatmah/khatmah_reader_screen.dart';
import 'package:quran_app/presentation/screens/juz/juz_detail_screen.dart';
import 'package:quran_app/presentation/screens/juz/juz_list_screen.dart';
import 'package:quran_app/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_auth_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_student_sign_up_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_announcements_list_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_student_dashboard_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_student_live_session_detail_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_live_session_detail_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_student_task_detail_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_parent_sign_up_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_kyc_onboarding_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_kyc_details_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_dashboard_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_task_detail_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_schedule_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_earnings_detail_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_teacher_review_submission_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_parent_dashboard_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_student_courses_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_entrance_exam_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_initial_assessment_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_course_checkout_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_assessment_complete_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_assessment_method_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_live_session_booking_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/quran_learning_culuma_selection_screen.dart';
import 'package:quran_app/presentation/screens/reading/continue_reading_screen.dart';
import 'package:quran_app/presentation/screens/search/search_screen.dart';
import 'package:quran_app/presentation/screens/qiblah/qiblah_screen.dart';
import 'package:quran_app/presentation/screens/settings/downloads_screen.dart';
import 'package:quran_app/presentation/screens/settings/settings_screen.dart';
import 'package:quran_app/presentation/screens/surah/surah_screen.dart';
import 'package:quran_app/presentation/screens/surah/surah_arabic_screen.dart';
import 'package:quran_app/presentation/screens/surahs/surahs_list_screen.dart';
import 'package:quran_app/presentation/screens/surahs/surahs_arabic_list_screen.dart';
import 'package:quran_app/presentation/screens/names/names_list_screen.dart';
import 'package:quran_app/presentation/screens/islamic_calendar/islamic_calendar_screen.dart';
import 'package:quran_app/presentation/screens/masjid_finder/masjid_finder_screen.dart';
import 'package:quran_app/presentation/screens/prayer_times/prayer_times_screen.dart';
import 'package:quran_app/presentation/screens/tasbeeh/tasbeeh_screen.dart';
import 'package:quran_app/presentation/screens/tasbeeh/tasbeeh_settings_screen.dart';
import 'package:quran_app/presentation/screens/zakat/zakat_calculator_screen.dart';
import 'package:quran_app/presentation/screens/sadaqa/sadaqa_give_screen.dart';
import 'package:quran_app/presentation/screens/sadaqa/sadaqa_make_donation_screen.dart';
import 'package:quran_app/presentation/screens/sadaqa/sadaqa_recipient_detail_screen.dart';
import 'package:quran_app/presentation/screens/sadaqa/sadaqa_select_recipient_screen.dart';
import 'package:quran_app/presentation/screens/sadaqa/sadaqa_shell_scaffold.dart';
import 'package:quran_app/presentation/screens/sadaqa/sadaqa_payments_screen.dart';
import 'package:quran_app/presentation/screens/sadaqa/sadaqa_donor_chat_screen.dart';
import 'package:quran_app/presentation/screens/sadaqa/recipient_portal_screen.dart';
import 'package:quran_app/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:quran_app/presentation/screens/main_shell/main_shell_screen.dart';
import 'package:quran_app/presentation/screens/wallet/coins_wallet_screen.dart';
import 'package:quran_app/presentation/screens/wallet/coins_pack_payment_screen.dart';
import 'package:quran_app/presentation/screens/donation/donation_organizations_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/ql_chat_conversations_screen.dart';
import 'package:quran_app/presentation/screens/quran_learning/ql_chat_room_screen.dart';
import 'package:quran_app/presentation/screens/donation/donation_campaigns_screen.dart';
import 'package:quran_app/presentation/screens/donation/donation_checkout_screen.dart';
import 'package:quran_app/presentation/screens/donation/donation_payment_screen.dart';
import 'package:quran_app/presentation/screens/donation/donation_success_screen.dart';
import 'package:quran_app/presentation/screens/donation/my_donations_screen.dart';
import 'package:quran_app/presentation/screens/campaign/campaign_list_screen.dart';
import 'package:quran_app/presentation/screens/campaign/campaign_checkout_screen.dart';
// Announcements module
import 'package:quran_app/features/announcements/presentation/screens/announcements_list_screen.dart';
import 'package:quran_app/features/announcements/presentation/screens/announcement_detail_screen.dart';
// Events module
import 'package:quran_app/features/events/presentation/screens/events_list_screen.dart';
import 'package:quran_app/features/events/presentation/screens/event_details_screen.dart';
import 'package:quran_app/features/events/presentation/screens/book_ticket_screen.dart';
import 'package:quran_app/features/events/presentation/screens/event_payment_screen.dart';
import 'package:quran_app/features/events/presentation/screens/my_tickets_screen.dart';
import 'package:quran_app/features/events/presentation/screens/scanner_login_screen.dart';
import 'package:quran_app/features/events/presentation/screens/scanner_screen.dart';
// Issues module
import 'package:quran_app/features/issues/presentation/screens/report_issue_screen.dart';
import 'package:quran_app/features/issues/presentation/screens/my_issues_screen.dart';
import 'package:quran_app/features/issues/presentation/screens/issue_detail_screen.dart';
// Posts module
import 'package:quran_app/features/posts/presentation/screens/posts_list_screen.dart';
import 'package:quran_app/features/posts/presentation/screens/post_detail_screen.dart';
// E-Learning module
import 'package:quran_app/features/elearning/lms_currency.dart';
import 'package:quran_app/features/elearning/presentation/screens/elearning_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/course_detail_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/enrollment_detail_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/lesson_viewer_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/create_course_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/add_lesson_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/course_enrollment_details_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/course_enrollment_payment_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/quiz_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/course_exam_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/course_reviews_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/certificate_preview_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/instructor_profile_screen.dart';
import 'package:quran_app/features/elearning/presentation/screens/lms_product_content_screen.dart';
import 'package:quran_app/features/chat/data/chat_service.dart';
import 'package:quran_app/features/chat/presentation/screens/chat_room_screen.dart';
// Hajj & Umrah module
import 'package:quran_app/features/hajj_umrah/presentation/screens/hajj_landing_screen.dart';
import 'package:quran_app/features/hajj_umrah/presentation/screens/hajj_application_form.dart';
import 'package:quran_app/features/hajj_umrah/presentation/screens/hajj_my_applications_screen.dart';
import 'package:quran_app/features/hajj_umrah/presentation/screens/hajj_application_detail_screen.dart';
import 'package:quran_app/features/hajj_umrah/presentation/screens/hajj_application_payment_screen.dart';
import 'package:quran_app/features/hajj_umrah/presentation/screens/hajj_packages_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter({bool showOnboarding = false}) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    observers: <NavigatorObserver>[appRouteObserver],
    // Always start at /auth-gate which validates the token server-side
    // (unless we need to show onboarding first)
    initialLocation: showOnboarding ? '/onboarding' : '/auth-gate',
    debugLogDiagnostics: true,
    routes: [
      // ── Auth Gate (initial landing) ──
      GoRoute(
        path: '/auth-gate',
        name: 'authGate',
        builder: (context, state) => const AuthGateScreen(),
      ),
      // ── Auth ──
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/beneficiary',
        name: 'sadaqaBeneficiaryPortal',
        builder: (context, state) => const RecipientPortalScreen(),
      ),
      GoRoute(
        path: '/sign-up',
        name: 'signUp',
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/verify-otp',
        name: 'verifyOtp',
        builder: (context, state) => const OtpVerificationScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        name: 'forgotPassword',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/quran-learning',
        name: 'quranLearning',
        builder: (context, state) => const QuranLearningAuthScreen(),
        routes: [
          GoRoute(
            path: 'sign-up',
            name: 'quranLearningStudentSignUp',
            builder: (context, state) =>
                const QuranLearningStudentSignUpScreen(),
          ),
          GoRoute(
            path: 'sign-up-teacher',
            name: 'quranLearningTeacherSignUp',
            builder: (context, state) =>
                const QuranLearningTeacherParentSignUpScreen(
                  kind: QuranLearningSimpleSignupKind.teacher,
                ),
          ),
          GoRoute(
            path: 'sign-up-parent',
            name: 'quranLearningParentSignUp',
            builder: (context, state) =>
                const QuranLearningTeacherParentSignUpScreen(
                  kind: QuranLearningSimpleSignupKind.parent,
                ),
          ),
          GoRoute(
            path: 'teacher-kyc-onboarding',
            name: 'quranLearningTeacherKycOnboarding',
            builder: (context, state) =>
                const QuranLearningTeacherKycOnboardingScreen(),
          ),
          GoRoute(
            path: 'teacher-kyc-details',
            name: 'quranLearningTeacherKycDetails',
            builder: (context, state) =>
                const QuranLearningTeacherKycDetailsScreen(),
          ),
          GoRoute(
            path: 'entrance-exam',
            name: 'quranLearningEntranceExam',
            builder: (context, state) =>
                const QuranLearningEntranceExamScreen(),
          ),
          GoRoute(
            path: 'initial-assessment',
            name: 'quranLearningInitialAssessment',
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>? ?? {};
              return QuranLearningInitialAssessmentScreen(
                courseTitle: extra['courseTitle']?.toString() ?? 'your course',
              );
            },
          ),
          GoRoute(
            path: 'student-dashboard',
            name: 'quranLearningStudentDashboard',
            builder: (context, state) =>
                const QuranLearningStudentDashboardScreen(),
          ),
          GoRoute(
            path: 'announcements',
            name: 'quranLearningAnnouncements',
            builder: (context, state) =>
                const QuranLearningAnnouncementsListScreen(),
          ),
          GoRoute(
            path: 'student-task',
            name: 'quranLearningStudentTask',
            builder: (context, state) {
              final extra = state.extra;
              final map = extra is Map<String, dynamic>
                  ? Map<String, dynamic>.from(extra)
                  : <String, dynamic>{};
              return QuranLearningStudentTaskDetailScreen(task: map);
            },
          ),
          GoRoute(
            path: 'student-live-session',
            name: 'quranLearningStudentLiveSession',
            builder: (context, state) {
              final extra = state.extra;
              final map = extra is Map<String, dynamic>
                  ? Map<String, dynamic>.from(extra)
                  : <String, dynamic>{};
              return QuranLearningStudentLiveSessionDetailScreen(session: map);
            },
          ),
          GoRoute(
            path: 'teacher-live-session',
            name: 'quranLearningTeacherLiveSession',
            builder: (context, state) {
              final extra = state.extra;
              final map = extra is Map<String, dynamic>
                  ? Map<String, dynamic>.from(extra)
                  : <String, dynamic>{};
              return QuranLearningTeacherLiveSessionDetailScreen(
                initialSession: map,
              );
            },
          ),
          GoRoute(
            path: 'teacher-dashboard',
            name: 'quranLearningTeacherDashboard',
            builder: (context, state) =>
                const QuranLearningTeacherDashboardScreen(),
          ),
          GoRoute(
            path: 'teacher-task-detail',
            name: 'quranLearningTeacherTaskDetail',
            builder: (context, state) {
              final extra = state.extra;
              final map = extra is Map<String, dynamic>
                  ? Map<String, dynamic>.from(extra)
                  : <String, dynamic>{};
              return QuranLearningTeacherTaskDetailScreen(initialTask: map);
            },
          ),
          GoRoute(
            path: 'teacher-schedule',
            name: 'quranLearningTeacherSchedule',
            builder: (context, state) =>
                const QuranLearningTeacherScheduleScreen(),
          ),
          GoRoute(
            path: 'teacher-earnings',
            name: 'quranLearningTeacherEarnings',
            builder: (context, state) =>
                const QuranLearningTeacherEarningsDetailScreen(),
          ),
          GoRoute(
            path: 'teacher-review-submission',
            name: 'quranLearningTeacherReviewSubmission',
            builder: (context, state) {
              final extra = state.extra;
              final map = extra is Map<String, dynamic>
                  ? Map<String, dynamic>.from(extra)
                  : <String, dynamic>{};
              return QuranLearningTeacherReviewSubmissionScreen(review: map);
            },
          ),
          GoRoute(
            path: 'parent-dashboard',
            name: 'quranLearningParentDashboard',
            builder: (context, state) =>
                const QuranLearningParentDashboardScreen(),
          ),
          GoRoute(
            path: 'chat',
            name: 'quranLearningChat',
            builder: (context, state) => const QlChatConversationsScreen(),
            routes: [
              GoRoute(
                path: 'room',
                name: 'quranLearningChatRoom',
                builder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>? ?? {};
                  return QlChatRoomScreen(
                    roomId: extra['roomId']?.toString() ?? '',
                    targetName: extra['targetName']?.toString() ?? 'Chat',
                    targetUserId: extra['targetUserId']?.toString(),
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: 'student-courses',
            name: 'quranLearningStudentCourses',
            builder: (context, state) =>
                const QuranLearningStudentCoursesScreen(),
          ),
          GoRoute(
            path: 'checkout',
            name: 'quranLearningCheckout',
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>? ?? {};
              return QuranLearningCourseCheckoutScreen(
                courseTitle: extra['courseTitle']?.toString() ?? 'Course',
                courseSubtitle:
                    extra['courseSubtitle']?.toString() ??
                    'Quran learning course',
                priceLabel: extra['priceLabel']?.toString() ?? 'Free',
                isFree: extra['isFree'] == true,
              );
            },
          ),
          GoRoute(
            path: 'assessment-complete',
            name: 'quranLearningAssessmentComplete',
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>? ?? {};
              final scorePercent =
                  (extra['scorePercent'] as num?)?.toInt() ?? 0;
              final correct = (extra['correct'] as num?)?.toInt() ?? 0;
              final total = (extra['total'] as num?)?.toInt() ?? 0;
              return QuranLearningAssessmentCompleteScreen(
                scorePercent: scorePercent,
                correct: correct,
                total: total,
                levelName: extra['levelName']?.toString(),
                levelDescription: extra['levelDescription']?.toString(),
                teacherName: extra['teacherName']?.toString(),
                teacherSubtitle: extra['teacherSubtitle']?.toString(),
              );
            },
          ),
          GoRoute(
            path: 'assessment-method',
            name: 'quranLearningAssessmentMethod',
            builder: (context, state) =>
                const QuranLearningAssessmentMethodScreen(),
          ),
          GoRoute(
            path: 'culuma-selection',
            name: 'quranLearningCulumaSelection',
            builder: (context, state) =>
                const QuranLearningCulumaSelectionScreen(),
          ),
          GoRoute(
            path: 'live-session-booking',
            name: 'quranLearningLiveSessionBooking',
            builder: (context, state) =>
                const QuranLearningLiveSessionBookingScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/profile-completion',
        name: 'profileCompletion',
        builder: (context, state) => const ProfileCompletionScreen(),
      ),
      GoRoute(
        path: '/kyc/status',
        name: 'kycStatus',
        builder: (context, state) => const KycStatusScreen(),
      ),
      GoRoute(
        path: '/kyc/upload',
        name: 'kycUpload',
        builder: (context, state) => const KycUploadScreen(),
      ),
      // Sadaqa chat — opened from system notification tap
      GoRoute(
        path: '/chat/room',
        name: 'chatRoomDeepLink',
        builder: (context, state) {
          final extra = state.extra;
          final map = extra is Map<String, dynamic>
              ? extra
              : extra is Map
              ? Map<String, dynamic>.from(extra)
              : null;
          if (map == null) {
            return Scaffold(
              body: Center(
                child: Text(
                  'Invalid chat link',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            );
          }
          final roomId = map['roomId']?.toString() ?? '';
          if (roomId.isEmpty) {
            return Scaffold(
              body: Center(
                child: Text(
                  'Missing chat room',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            );
          }
          final ct = map['chatType']?.toString() ?? 'recipient_donor';
          final chatType = ct == 'recipient_admin'
              ? ChatType.recipientAdmin
              : ChatType.recipientDonor;
          return ChatRoomScreen(
            roomId: roomId,
            chatType: chatType,
            recipientId: map['recipientId']?.toString() ?? '',
            recipientName: map['recipientName']?.toString() ?? '',
            chatTitle: map['chatTitle']?.toString(),
            senderType: map['senderType']?.toString() ?? 'recipient',
          );
        },
      ),
      // Onboarding
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),

      // Redirect root to /home (main app with bottom nav)
      GoRoute(path: '/', redirect: (context, state) => '/home'),

      // Main app screen: bottom nav + Home, Profile, Donation, Campaign
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (context, state) => const MainShellScreen(),
      ),
      GoRoute(
        path: '/coins',
        name: 'coinsWallet',
        builder: (context, state) => const CoinsWalletScreen(),
      ),
      GoRoute(
        path: '/coins/payment',
        name: 'coinPackPayment',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final raw = extra['package'];
          if (raw is! Map) {
            return const Scaffold(
              body: Center(child: Text('Invalid coin pack.')),
            );
          }
          return CoinsPackPaymentScreen(
            package: Map<String, dynamic>.from(raw),
          );
        },
      ),

      // Donation flow: category → organizations → checkout
      GoRoute(
        path: '/donation/list',
        name: 'donationList',
        builder: (context, state) => const MyDonationsScreen(),
      ),
      GoRoute(
        path: '/donation/organizations',
        name: 'donationOrganizations',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final category = extra?['category'] as String? ?? '';
          return DonationOrganizationsScreen(category: category);
        },
      ),
      GoRoute(
        path: '/donation/campaigns',
        name: 'donationCampaigns',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final org = extra['organization'];
          return DonationCampaignsScreen(
            organizationId: extra['organizationId'] as String? ?? '',
            organizationName: extra['organizationName'] as String? ?? '',
            category: extra['category'] as String? ?? '',
            organization: org is Map<String, dynamic> ? org : null,
          );
        },
      ),
      GoRoute(
        path: '/donation/checkout',
        name: 'donationCheckout',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final org = extra['organization'];
          return DonationCheckoutScreen(
            organizationId: extra['organizationId'] as String? ?? '',
            organizationName: extra['organizationName'] as String? ?? '',
            category: extra['category'] as String? ?? '',
            organization: org is Map<String, dynamic> ? org : null,
            campaignId: extra['campaignId'] as String?,
            campaignName: extra['campaignName'] as String?,
            campaign: extra['campaign'] is Map<String, dynamic>
                ? extra['campaign'] as Map<String, dynamic>
                : null,
          );
        },
      ),
      GoRoute(
        path: '/donation/payment',
        name: 'donationPayment',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return DonationPaymentScreen(
            organizationId: extra['organizationId'] as String? ?? '',
            organizationName: extra['organizationName'] as String? ?? '',
            category: extra['category'] as String? ?? '',
            organizationCampaignId: extra['organizationCampaignId'] as String?,
            campaignId: extra['campaignId'] as String?,
            campaignCategoryId: extra['campaignCategoryId'] as String?,
            campaignCategoryName: extra['campaignCategoryName'] as String?,
            sadaqaStandalone: extra['sadaqaStandalone'] == true,
          );
        },
      ),

      GoRoute(
        path: '/donation/success',
        name: 'donationSuccess',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final rawGroup = extra['sadaqaGroupSaveRecipients'];
          List<Map<String, dynamic>>? groupSave;
          if (rawGroup is List) {
            groupSave = rawGroup
                .map(
                  (e) => Map<String, dynamic>.from(e as Map<dynamic, dynamic>),
                )
                .toList();
          }
          return DonationSuccessScreen(
            amount: (extra['amount'] as num?)?.toDouble() ?? 0,
            currency: extra['currency'] as String? ?? 'ETB',
            recipientName: extra['recipientName'] as String? ?? 'this cause',
            courseEnrollment: extra['courseEnrollment'] == true,
            coinPurchase: extra['coinPurchase'] == true,
            coinsAdded: (extra['coinsAdded'] as num?)?.toInt(),
            sadaqaRecurring: extra['sadaqaRecurring'] == true,
            recurringScheduleSummary: extra['recurringSchedule'] as String?,
            sadaqaRecipientsForGroupSave: groupSave,
          );
        },
      ),

      // Campaign flow: categories → list (by category) → checkout → payment (same as Donation)
      GoRoute(
        path: '/campaign/list',
        name: 'campaignList',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return CampaignListScreen(
            categoryId: extra['categoryId'] as String? ?? '',
            categorySlug: extra['categorySlug'] as String? ?? '',
            categoryName: extra['categoryName'] as String? ?? '',
          );
        },
      ),
      GoRoute(
        path: '/campaign/checkout',
        name: 'campaignCheckout',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final campaign = extra['campaign'];
          return CampaignCheckoutScreen(
            campaign: campaign is Map<String, dynamic>
                ? campaign
                : <String, dynamic>{},
            selectedCategoryId: extra['selectedCategoryId'] as String?,
            selectedCategoryName: extra['selectedCategoryName'] as String?,
          );
        },
      ),

      // Surahs List
      GoRoute(
        path: '/surahs',
        name: 'surahs',
        builder: (context, state) => const SurahsListScreen(),
      ),

      // Surah Detail (with translation)
      GoRoute(
        path: '/surah/:surahId',
        name: 'surah',
        builder: (context, state) {
          final surahId = int.parse(state.pathParameters['surahId']!);
          final ayahParam = state.uri.queryParameters['ayah'];
          final initialAyah = ayahParam != null
              ? int.tryParse(ayahParam)
              : null;
          return SurahScreen(surahId: surahId, initialAyah: initialAyah);
        },
      ),

      // Surahs List (Arabic Only)
      GoRoute(
        path: '/surahs-arabic',
        name: 'surahsArabic',
        builder: (context, state) => const SurahsArabicListScreen(),
      ),

      // Surah Detail (Arabic Only - No translation, No tafsir)
      GoRoute(
        path: '/surah-arabic/:surahId',
        name: 'surahArabic',
        builder: (context, state) {
          final surahId = int.parse(state.pathParameters['surahId']!);
          final ayahParam = state.uri.queryParameters['ayah'];
          final initialAyah = ayahParam != null
              ? int.tryParse(ayahParam)
              : null;
          return SurahArabicScreen(surahId: surahId, initialAyah: initialAyah);
        },
      ),

      // Juz List
      GoRoute(
        path: '/juz',
        name: 'juzList',
        builder: (context, state) => const JuzListScreen(),
      ),

      // Juz Detail
      GoRoute(
        path: '/juz/:juzNumber/detail',
        name: 'juzDetail',
        builder: (context, state) {
          final juzNumber = int.parse(state.pathParameters['juzNumber']!);
          return JuzDetailScreen(juzNumber: juzNumber);
        },
      ),

      // Legacy Juz route (redirect to detail)
      GoRoute(
        path: '/juz/:juzNumber',
        name: 'juz',
        redirect: (context, state) {
          final juzNumber = state.pathParameters['juzNumber'];
          return '/juz/$juzNumber/detail';
        },
      ),

      // Audio Player
      GoRoute(
        path: '/audio',
        name: 'audio',
        builder: (context, state) => const AudioPlayerScreen(),
      ),
      GoRoute(
        path: '/audio/:surahId',
        name: 'audioSurah',
        builder: (context, state) {
          final surahId = int.parse(state.pathParameters['surahId']!);
          return AudioPlayerScreen(surahId: surahId);
        },
      ),

      // Duas/Adhkar
      GoRoute(
        path: '/duas',
        name: 'duas',
        builder: (context, state) => const DuasListScreen(),
      ),
      GoRoute(
        path: '/duas/:categoryId',
        name: 'duaCategory',
        builder: (context, state) {
          final categoryId = int.parse(state.pathParameters['categoryId']!);
          final duaIdParam = state.uri.queryParameters['duaId'];
          final initialDuaId = duaIdParam != null
              ? int.tryParse(duaIdParam)
              : null;
          return DuaCategoryScreen(
            categoryId: categoryId,
            initialDuaId: initialDuaId,
          );
        },
      ),

      // Bookmarks
      GoRoute(
        path: '/bookmarks',
        name: 'bookmarks',
        builder: (context, state) => const BookmarksScreen(),
      ),

      // Continue Reading
      GoRoute(
        path: '/reading',
        name: 'reading',
        builder: (context, state) => const ContinueReadingScreen(),
      ),

      // Search
      GoRoute(
        path: '/search',
        name: 'search',
        builder: (context, state) => const SearchScreen(),
      ),

      // Qiblah Direction
      GoRoute(
        path: '/qiblah',
        name: 'qiblah',
        builder: (context, state) => const QiblahScreen(),
      ),

      // Prayer Times
      GoRoute(
        path: '/prayer-times',
        name: 'prayerTimes',
        builder: (context, state) => const PrayerTimesScreen(),
      ),

      // Masjid Finder
      GoRoute(
        path: '/masjid-finder',
        name: 'masjidFinder',
        builder: (context, state) => const MasjidFinderScreen(),
      ),

      // Tasbeeh Counter
      GoRoute(
        path: '/tasbeeh',
        name: 'tasbeeh',
        builder: (context, state) => const TasbeehScreen(),
      ),

      // Tasbeeh Settings
      GoRoute(
        path: '/tasbeeh-settings',
        name: 'tasbeehSettings',
        builder: (context, state) => const TasbeehSettingsScreen(),
      ),

      // 99 Names of Allah (Asma'ul Husna)
      GoRoute(
        path: '/asma-ul-husna',
        name: 'asmaUlHusna',
        builder: (context, state) =>
            const NamesListScreen(type: NamesScreenType.asmaUlHusna),
      ),

      // Names of Rasool (SAW)
      GoRoute(
        path: '/names-of-rasul',
        name: 'namesOfRasul',
        builder: (context, state) =>
            const NamesListScreen(type: NamesScreenType.namesOfRasul),
      ),

      // Islamic Calendar (Hijri)
      GoRoute(
        path: '/islamic-calendar',
        name: 'islamicCalendar',
        builder: (context, state) => const IslamicCalendarScreen(),
      ),

      // Zakat Calculator
      GoRoute(
        path: '/zakat',
        name: 'zakat',
        builder: (context, state) => const ZakatCalculatorScreen(),
      ),

      // Sadaqa (charity) — beneficiary list, then amounts + standalone checkout
      GoRoute(
        path: '/sadaqa/select-recipient',
        name: 'sadaqaSelectRecipient',
        builder: (context, state) =>
            const SadaqaShellScaffold(child: SadaqaSelectRecipientScreen()),
      ),
      GoRoute(
        path: '/sadaqa/give',
        name: 'sadaqaGive',
        builder: (context, state) =>
            const SadaqaShellScaffold(child: SadaqaGiveScreen()),
      ),
      GoRoute(
        path: '/sadaqa/payments',
        name: 'sadaqaPayments',
        builder: (context, state) =>
            const SadaqaShellScaffold(child: SadaqaPaymentsScreen()),
      ),
      GoRoute(
        path: '/sadaqa/chat',
        name: 'sadaqaDonorChat',
        builder: (context, state) =>
            const SadaqaShellScaffold(child: SadaqaDonorChatScreen()),
      ),
      GoRoute(
        path: '/sadaqa/make-donation',
        name: 'sadaqaMakeDonation',
        builder: (context, state) =>
            const SadaqaShellScaffold(child: SadaqaMakeDonationScreen()),
      ),
      GoRoute(
        path: '/sadaqa/recipient-detail',
        name: 'sadaqaRecipientDetail',
        builder: (context, state) {
          final extra = state.extra;
          final map = extra is Map<String, dynamic>
              ? extra
              : extra is Map
              ? Map<String, dynamic>.from(extra)
              : null;
          final id = map?['id']?.toString() ?? '';
          if (map == null || id.isEmpty) {
            return SadaqaShellScaffold(
              child: Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Recipient not found.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
          return SadaqaShellScaffold(
            child: SadaqaRecipientDetailScreen(recipient: map),
          );
        },
      ),

      // Khatmah
      GoRoute(
        path: '/khatmah',
        name: 'khatmah',
        builder: (context, state) => const KhatmahScreen(),
      ),
      GoRoute(
        path: '/khatmah/setup',
        name: 'khatmahSetup',
        builder: (context, state) => const KhatmahSetupScreen(),
      ),
      GoRoute(
        path: '/khatmah/reminders',
        name: 'khatmahReminders',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>;
          return KhatmahReminderScreen(
            durationDays: extra['durationDays'] as int,
            pagesPerDay: extra['pagesPerDay'] as int,
          );
        },
      ),
      GoRoute(
        path: '/khatmah/reader',
        name: 'khatmahReader',
        builder: (context, state) => const KhatmahReaderScreen(),
      ),

      // Settings
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),

      // Downloads Management
      GoRoute(
        path: '/downloads',
        name: 'downloads',
        builder: (context, state) => const DownloadsScreen(),
      ),

      // About
      GoRoute(
        path: '/about',
        name: 'about',
        builder: (context, state) => const AboutScreen(),
      ),

      // Notifications (in-app messages from admin)
      GoRoute(
        path: '/notifications',
        name: 'notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),

      // ── Announcements Module ───────────────────────────────────────────────
      GoRoute(
        path: '/announcements',
        name: 'announcements',
        builder: (context, state) => const AnnouncementsListScreen(),
      ),
      GoRoute(
        path: '/announcements/:announcementId',
        name: 'announcementDetail',
        builder: (context, state) {
          final announcementId = state.pathParameters['announcementId']!;
          return AnnouncementDetailScreen(announcementId: announcementId);
        },
      ),

      // ── Events Module ──────────────────────────────────────────────────────
      GoRoute(
        path: '/events',
        name: 'events',
        builder: (context, state) => const EventsListScreen(),
      ),
      GoRoute(
        path: '/events/my-tickets',
        name: 'myTickets',
        builder: (context, state) => const MyTicketsScreen(),
      ),
      GoRoute(
        path: '/events/:eventId',
        name: 'eventDetails',
        builder: (context, state) {
          final eventId = state.pathParameters['eventId']!;
          return EventDetailsScreen(eventId: eventId);
        },
      ),
      GoRoute(
        path: '/events/:eventId/book',
        name: 'bookTicket',
        builder: (context, state) {
          final eventId = state.pathParameters['eventId']!;
          final extra = state.extra as Map<String, dynamic>?;
          return BookTicketScreen(eventId: eventId, extra: extra);
        },
      ),
      GoRoute(
        path: '/events/:eventId/payment',
        name: 'eventPayment',
        builder: (context, state) {
          final eventId = state.pathParameters['eventId']!;
          final extra = state.extra as Map<String, dynamic>?;
          return EventPaymentScreen(eventId: eventId, extra: extra);
        },
      ),

      // ── Event Scanner (Staff) ──────────────────────────────────────────────
      GoRoute(
        path: '/scanner/login',
        name: 'scannerLogin',
        builder: (context, state) => const ScannerLoginScreen(),
      ),
      GoRoute(
        path: '/scanner',
        name: 'scanner',
        builder: (context, state) => const ScannerScreen(),
      ),

      // ── Posts module ──
      GoRoute(
        path: '/posts',
        name: 'posts',
        builder: (context, state) => const PostsListScreen(),
      ),
      GoRoute(
        path: '/posts/:postId',
        name: 'postDetail',
        builder: (context, state) {
          final postId = state.pathParameters['postId']!;
          return PostDetailScreen(postId: postId);
        },
      ),

      // ── Issues module ──
      GoRoute(
        path: '/issues/report',
        name: 'reportIssue',
        builder: (context, state) => const ReportIssueScreen(),
      ),
      GoRoute(
        path: '/issues/my',
        name: 'myIssues',
        builder: (context, state) => const MyIssuesScreen(),
      ),
      GoRoute(
        path: '/issues/:id',
        name: 'issueDetail',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return IssueDetailScreen(issueId: id);
        },
      ),

      // ── E-Learning module ──
      GoRoute(
        path: '/e-learning',
        name: 'eLearning',
        builder: (context, state) {
          final tab = state.uri.queryParameters['tab'];
          // 0 Dashboard, 1 Courses, 2 My Courses, 3 Certificates
          final initialTabIndex = switch (tab) {
            'courses' => 1,
            'my-courses' => 2,
            'certificates' => 3,
            'dashboard' => 0,
            _ => 0,
          };
          return ELearningScreen(initialTabIndex: initialTabIndex);
        },
      ),
      GoRoute(
        path: '/e-learning/create-course',
        name: 'createCourse',
        builder: (context, state) => const CreateCourseScreen(),
      ),
      GoRoute(
        path: '/e-learning/instructor/:instructorId',
        name: 'instructorProfile',
        builder: (context, state) {
          final instructorId = state.pathParameters['instructorId']!;
          return InstructorProfileScreen(instructorId: instructorId);
        },
      ),
      GoRoute(
        path: '/e-learning/lms-product-content',
        name: 'lmsProductContent',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return LmsProductContentScreen(
            title: extra['title']?.toString() ?? 'Material',
            url: extra['url']?.toString() ?? '',
            mimeType: extra['mimeType']?.toString(),
            fileName: extra['fileName']?.toString(),
          );
        },
      ),
      GoRoute(
        path: '/e-learning/course/:courseId',
        name: 'courseDetail',
        builder: (context, state) {
          final courseId = state.pathParameters['courseId']!;
          return CourseDetailWithEnrollScreen(courseId: courseId);
        },
        routes: [
          GoRoute(
            path: 'add-lesson',
            name: 'addLesson',
            builder: (context, state) {
              final courseId = state.pathParameters['courseId']!;
              final enrollmentId = state.uri.queryParameters['enrollmentId'];
              final defaultOrder =
                  int.tryParse(state.uri.queryParameters['order'] ?? '0') ?? 0;
              return AddLessonScreen(
                courseId: courseId,
                enrollmentId: enrollmentId,
                defaultOrder: defaultOrder,
              );
            },
          ),
          GoRoute(
            path: 'enroll-details',
            name: 'courseEnrollDetails',
            builder: (context, state) {
              final courseId = state.pathParameters['courseId']!;
              final extra = state.extra as Map<String, dynamic>? ?? {};
              final fee = extra['enrollmentFee'];
              final rawFields = extra['enrollmentCustomFields'];
              final fields = <Map<String, dynamic>>[];
              if (rawFields is List) {
                for (final e in rawFields) {
                  if (e is Map) {
                    fields.add(Map<String, dynamic>.from(e));
                  }
                }
              }
              return CourseEnrollmentDetailsScreen(
                courseId: courseId,
                courseTitle: extra['courseTitle']?.toString() ?? 'Course',
                enrollmentFee: fee is num
                    ? fee.toDouble()
                    : kLmsDefaultEnrollmentFeeEtb,
                enrollmentCustomFields: fields,
              );
            },
          ),
          GoRoute(
            path: 'enroll-payment',
            name: 'courseEnrollPayment',
            builder: (context, state) {
              final courseId = state.pathParameters['courseId']!;
              final extra = state.extra as Map<String, dynamic>? ?? {};
              return CourseEnrollmentPaymentScreen(
                courseId: courseId,
                enrollmentData: extra,
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: '/e-learning/enrollment/:enrollmentId',
        name: 'enrollmentDetail',
        builder: (context, state) {
          final enrollmentId = state.pathParameters['enrollmentId']!;
          return EnrollmentDetailScreen(enrollmentId: enrollmentId);
        },
      ),
      GoRoute(
        path: '/e-learning/enrollment/:enrollmentId/lesson/:lessonId',
        name: 'lessonViewer',
        builder: (context, state) {
          final enrollmentId = state.pathParameters['enrollmentId']!;
          final lessonId = state.pathParameters['lessonId']!;
          return LessonViewerScreen(
            enrollmentId: enrollmentId,
            lessonId: lessonId,
          );
        },
      ),
      GoRoute(
        path: '/e-learning/enrollment/:enrollmentId/lesson/:lessonId/quiz',
        name: 'lessonQuiz',
        builder: (context, state) {
          final enrollmentId = state.pathParameters['enrollmentId']!;
          final lessonId = state.pathParameters['lessonId']!;
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final lessonTitle = extra['lessonTitle']?.toString() ?? 'Quiz';
          final openLatestResults = extra['openLatestResults'] == true;
          return QuizScreen(
            lessonId: lessonId,
            enrollmentId: enrollmentId,
            lessonTitle: lessonTitle,
            openLatestResults: openLatestResults,
          );
        },
      ),
      GoRoute(
        path: '/e-learning/enrollment/:enrollmentId/course-exam/:examId',
        name: 'courseExam',
        builder: (context, state) {
          final enrollmentId = state.pathParameters['enrollmentId']!;
          final examId = state.pathParameters['examId']!;
          return CourseExamScreen(enrollmentId: enrollmentId, examId: examId);
        },
      ),
      GoRoute(
        path: '/e-learning/certificate/:enrollmentId',
        name: 'certificatePreview',
        builder: (context, state) {
          final enrollmentId = state.pathParameters['enrollmentId']!;
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return CertificatePreviewScreen(
            enrollmentId: enrollmentId,
            courseTitle: extra['courseTitle']?.toString() ?? 'Certificate',
          );
        },
      ),
      // ── Hajj & Umrah Module ───────────────────────────────────────────────────
      GoRoute(
        path: '/hajj',
        name: 'hajj',
        builder: (context, state) => const HajjLandingScreen(),
      ),
      GoRoute(
        path: '/hajj/apply',
        name: 'hajjApply',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return HajjApplicationForm(
            preselectedPackageId: extra['packageId'] as String?,
            preselectedPackageName: extra['packageName'] as String?,
            preselectedType: extra['preselectedType'] as String?,
            resumeDraft: extra['resumeDraft'] == true,
            skipDraftPrompt: extra['skipDraftPrompt'] == true,
          );
        },
      ),
      GoRoute(
        path: '/hajj/my-applications',
        name: 'hajjMyApplications',
        builder: (context, state) => const HajjMyApplicationsScreen(),
      ),
      GoRoute(
        path: '/hajj/application/:id/pay',
        name: 'hajjApplicationPay',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return HajjApplicationPaymentScreen(applicationId: id);
        },
      ),
      GoRoute(
        path: '/hajj/application/:id',
        name: 'hajjApplicationDetail',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return HajjApplicationDetailScreen(applicationId: id);
        },
      ),
      GoRoute(
        path: '/hajj/packages',
        name: 'hajjPackages',
        builder: (context, state) => const HajjPackagesScreen(),
      ),

      GoRoute(
        path: '/e-learning/course/:courseId/reviews',
        name: 'courseReviews',
        builder: (context, state) {
          final courseId = state.pathParameters['courseId']!;
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final courseTitle =
              extra['courseTitle']?.toString() ?? 'Course Reviews';
          final isEnrolled = extra['isEnrolled'] as bool? ?? false;
          final userId = extra['userId']?.toString();
          return CourseReviewsScreen(
            courseId: courseId,
            courseTitle: courseTitle,
            isEnrolled: isEnrolled,
            userId: userId,
          );
        },
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text('Page not found: ${state.uri}'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.go('/home'),
              child: const Text('Go Home'),
            ),
          ],
        ),
      ),
    ),
  );
}
