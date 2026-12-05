import { RequestHandler, Router } from 'express';
import { AuthController } from '../controllers/authController';
import { TopicController } from '../controllers/topicController';
import { QuestionController } from '../controllers/questionController';
import { ExamController } from '../controllers/examController';
import { optionalAuth, requireAdmin, requireAuth } from '../middleware/auth';
import { ProfileController } from '../controllers/profileController';
import { RoutineController } from '../controllers/routineController';
import { WrittenQuestionController, writtenAnswerUpload } from '../controllers/writtenQuestionController';
import { ExamBatchController } from '../controllers/examBatchController';
import { NotificationController } from '../controllers/notificationController';
import { BookController } from '../controllers/bookController';
import { PublicationController, publicationUpload } from '../controllers/publicationController';
import { VivaController } from '../controllers/vivaController';
import { MapQuestionController } from '../controllers/mapQuestionController';
import { LearningContentController, learningImageUpload } from '../controllers/learningContentController';
import { TopicVideoController } from '../controllers/topicVideoController';
import { CourseController, courseCoverUpload } from '../controllers/courseController';
import { BookmarkController } from '../controllers/bookmarkController';
import { UserManagementController } from '../controllers/userManagementController';
import { QuestionBankController } from '../controllers/questionBankController';

const router = Router();
const publicationUploadFields = publicationUpload.fields([
	{ name: 'pdf', maxCount: 1 },
	{ name: 'featureImage', maxCount: 1 },
	{ name: 'images', maxCount: 10 },
]);
const handlePublicationUpload: RequestHandler = (req, res, next) => {
	publicationUploadFields(req, res, (error) => {
		if (error) {
			return res.status(400).json({
				error: error instanceof Error ? error.message : 'File upload failed',
			});
		}
		next();
	});
};
const handleCourseCoverUpload: RequestHandler = (req, res, next) => {
	courseCoverUpload.single('coverImage')(req, res, (error) => {
		if (error) {
			return res.status(400).json({
				error: error instanceof Error ? error.message : 'Cover image upload failed',
			});
		}
		next();
	});
};

// --- AUTHENTICATION ROUTES ---
router.post('/auth/otp-request', AuthController.requestOtp);
router.post('/auth/otp-verify', AuthController.verifyOtp);
router.post('/auth/social-login', AuthController.socialLogin);
router.post('/auth/register', AuthController.register);
router.post('/auth/login', AuthController.login);

// --- STUDENT PROFILE ---
router.get('/profile', requireAuth, ProfileController.getProfile);
router.get('/profile/stats', requireAuth, ProfileController.getStats);
router.get('/profile/recent-activity', requireAuth, ProfileController.getRecentActivity);
router.put('/profile', requireAuth, ProfileController.updateProfile);
router.put('/profile/password', requireAuth, ProfileController.changePassword);

router.get('/bookmarks', requireAuth, BookmarkController.list);
router.post('/bookmarks', requireAuth, BookmarkController.add);
router.delete('/bookmarks/:itemType/:itemId', requireAuth, BookmarkController.remove);

router.get('/notifications', NotificationController.list);
router.post('/notifications', requireAdmin, NotificationController.create);
router.delete('/notifications/:id', requireAdmin, NotificationController.remove);

router.get('/publications', PublicationController.list);
router.post('/publications', requireAdmin, handlePublicationUpload, PublicationController.create);
router.get('/publications/:id/pdf', PublicationController.pdf);
router.get('/publications/:id', PublicationController.getById);
router.delete('/publications/:id', requireAdmin, PublicationController.remove);

router.get('/vivas', VivaController.list);
router.get('/vivas/:id', VivaController.get);
router.get('/admin/vivas', requireAdmin, VivaController.listAdmin);
router.get('/admin/vivas/:id', requireAdmin, VivaController.getAdmin);
router.post('/admin/vivas', requireAdmin, VivaController.create);
router.put('/admin/vivas/:id', requireAdmin, VivaController.update);
router.delete('/admin/vivas/:id', requireAdmin, VivaController.remove);

router.get('/maps', MapQuestionController.list);
router.get('/maps/subtopics', MapQuestionController.subtopics);
router.get('/admin/map-questions', requireAdmin, MapQuestionController.listAdmin);
router.post('/admin/map-questions', requireAdmin, MapQuestionController.saveBatch);
router.delete('/admin/map-questions/:id', requireAdmin, MapQuestionController.remove);

router.get('/learning-content', LearningContentController.list);
router.get('/learning-content/:id', LearningContentController.detail);
router.get('/admin/learning-content', requireAdmin, LearningContentController.listAdmin);
router.get('/admin/learning-content/topics', requireAdmin, LearningContentController.listTopics);
router.post('/admin/learning-content/topics', requireAdmin, LearningContentController.createTopic);
router.post('/admin/learning-content/bulk', requireAdmin, learningImageUpload.array('images', 20), LearningContentController.bulkSave);
router.post(
	'/admin/learning-content',
	requireAdmin,
	learningImageUpload.fields([
		{ name: 'image', maxCount: 1 },
		{ name: 'images', maxCount: 20 },
	]),
	LearningContentController.save,
);
router.delete('/admin/learning-content/:id', requireAdmin, LearningContentController.remove);

router.get('/topic-videos', TopicVideoController.list);
router.get('/admin/topic-videos', requireAdmin, TopicVideoController.list);
router.post('/admin/topic-videos', requireAdmin, TopicVideoController.create);
router.put('/admin/topic-videos/:id', requireAdmin, TopicVideoController.update);
router.delete('/admin/topic-videos/:id', requireAdmin, TopicVideoController.remove);

router.get('/books', BookController.listPublished);
router.get('/books/:id', BookController.getPublished);
router.get('/admin/books', requireAdmin, BookController.listAdmin);
router.post('/admin/books', requireAdmin, BookController.create);
router.get('/admin/books/:id', requireAdmin, BookController.getAdmin);
router.put('/admin/books/:id', requireAdmin, BookController.update);
router.delete('/admin/books/:id', requireAdmin, BookController.remove);

// --- STUDY ROUTINE ---
router.get('/routine', requireAuth, RoutineController.list);
router.post('/routine', requireAuth, RoutineController.create);
router.put('/routine/:id', requireAuth, RoutineController.update);
router.delete('/routine/:id', requireAuth, RoutineController.remove);

// --- TOPICS (CATEGORIES) ROUTES ---
router.post('/topics', requireAdmin, TopicController.createTopic);
router.get('/topics/tree', TopicController.getTopicsTree);
router.get('/topics/flat', TopicController.getTopicsFlat);
router.put('/topics/reorder', requireAdmin, TopicController.reorderTopics);
router.put('/topics/:id/move', requireAdmin, TopicController.moveTopic);
router.post('/topics/:id/copy-subtopics', requireAdmin, TopicController.copyTopicChildren);
router.post('/topics/:id/copy', requireAdmin, TopicController.copyTopic);
router.put('/topics/:id', requireAdmin, TopicController.updateTopic);
router.delete('/topics/:id', requireAdmin, TopicController.deleteTopic);

// --- QUESTIONS (MCQ) ROUTES ---
router.post('/questions', requireAdmin, QuestionController.createQuestion);
router.post('/questions/bulk', requireAdmin, QuestionController.bulkCreateQuestions);
router.get('/questions', QuestionController.getQuestions);
router.get('/questions/:id', QuestionController.getQuestionById);
router.put('/questions/:id', requireAdmin, QuestionController.updateQuestion);
router.delete('/questions/:id', requireAdmin, QuestionController.deleteQuestion);

router.get('/written-questions', WrittenQuestionController.list);
router.post('/written-questions', requireAdmin, WrittenQuestionController.create);
router.post('/written-question-sets', requireAdmin, WrittenQuestionController.createSet);
router.post('/written-exams/:topicId/submit', requireAuth, WrittenQuestionController.submit);
router.get('/written-exams/my-answers', requireAuth, WrittenQuestionController.myAnswers);
router.post(
	'/exam-batches/:batchId/exams/:examId/questions/:questionId/answers',
	requireAuth,
	writtenAnswerUpload.single('answer'),
	WrittenQuestionController.uploadAnswer,
);
router.get('/admin/written-exam-answers', requireAdmin, WrittenQuestionController.listAdminAnswers);
router.put('/admin/written-exam-answers/:submissionId', requireAdmin, WrittenQuestionController.reviewAnswer);

router.get('/admin/exam-batches', requireAdmin, ExamBatchController.list);
router.get('/exam-batches', ExamBatchController.list);
router.get('/exam-batches/mine', requireAuth, ExamBatchController.mine);
router.get('/admin/exam-batch-payments', requireAdmin, ExamBatchController.listPayments);
router.put('/admin/exam-batch-payments/:paymentId', requireAdmin, ExamBatchController.updatePayment);
router.get('/exam-batches/:batchId', optionalAuth, ExamBatchController.getById);
router.post('/exam-batches', requireAdmin, ExamBatchController.create);
router.put('/exam-batches/reorder', requireAdmin, ExamBatchController.reorder);
router.put('/exam-batches/:batchId', requireAdmin, ExamBatchController.update);
router.post('/exam-batches/:batchId/enroll', requireAuth, ExamBatchController.enroll);
router.post('/exam-batches/:batchId/payments', requireAuth, ExamBatchController.submitPayment);

router.get('/courses', optionalAuth, CourseController.list);
router.get('/courses/mine', requireAuth, CourseController.mine);
router.get('/courses/:courseId', optionalAuth, CourseController.get);
router.post('/courses/:courseId/enroll', requireAuth, CourseController.enroll);
router.post('/courses/:courseId/payments', requireAuth, CourseController.submitPayment);
router.post('/courses/modules/:moduleId/exam', requireAuth, CourseController.submitQuiz);
router.post('/courses/lessons/:lessonId/complete', requireAuth, CourseController.completeLesson);
router.get('/admin/courses', requireAdmin, CourseController.adminList);
router.post('/admin/courses', requireAdmin, handleCourseCoverUpload, CourseController.save);
router.get('/admin/courses/:courseId', requireAdmin, CourseController.adminGet);
router.put('/admin/courses/:courseId', requireAdmin, handleCourseCoverUpload, CourseController.save);
router.delete('/admin/courses/:courseId', requireAdmin, CourseController.remove);
router.get('/admin/course-payments', requireAdmin, CourseController.adminPayments);
router.put('/admin/course-payments/:paymentId', requireAdmin, CourseController.reviewPayment);

router.get('/admin/users', requireAdmin, UserManagementController.list);
router.post('/admin/users', requireAdmin, UserManagementController.create);
router.put('/admin/users/:userId', requireAdmin, UserManagementController.update);
router.delete('/admin/users/:userId', requireAdmin, UserManagementController.remove);
router.get('/admin/question-bank-sets', requireAdmin, QuestionBankController.listSets);
router.put('/admin/question-bank-sets/:type/:setId', requireAdmin, QuestionBankController.renameSet);
router.delete('/admin/question-bank-sets/:type/:setId', requireAdmin, QuestionBankController.deleteSet);

// --- EXAMS ENGINE ROUTES ---
router.post('/exams', requireAdmin, ExamController.createExam);
// Practice exams generated from a published question set are available to
// guests as well as signed-in users.
router.post('/exams/from-question-set', ExamController.createExam);
router.get('/admin/exam-results', requireAdmin, ExamController.getAdminResults);
router.put('/admin/exam-results/:attemptId', requireAdmin, ExamController.updateAdminResult);
router.get('/admin/exams', requireAdmin, ExamController.getAdminExams);
router.put('/admin/exams/:id', requireAdmin, ExamController.updateAdminExam);
router.delete('/admin/exams/:id', requireAdmin, ExamController.deleteAdminExam);
router.get('/exams', ExamController.getExams);
router.get('/exams/mine', requireAuth, ExamController.getMyExams);
router.get('/exams/:id', ExamController.getExamById);
router.post('/exams/generate-dynamic', requireAuth, ExamController.generateDynamicExam);
router.post('/exams/:examId/submit', ExamController.submitExam);
router.get('/exams/:examId/leaderboard', ExamController.getExamLeaderboard);
router.get('/exams/:examId/participants', requireAuth, ExamController.getExamParticipants);

export default router;
