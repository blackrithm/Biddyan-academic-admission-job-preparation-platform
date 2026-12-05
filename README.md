# Bidwaan

**বিদ্বান (Bidwaan) - Academic, Admission & Job Preparation Platform**

Bidwaan is a Bengali-first preparation platform for academic, admission, BCS,
bank, and government job examinations. It includes a Flutter client, a
TypeScript/Express API, PostgreSQL persistence, and Redis-powered leaderboards.

## Features

- OTP and social-login demo flows
- Separate Student and Admin login options with role-aware authentication
- Exam categories and study sections
- Dynamic category tabs with isolated subjects, chapters, and question-bank sets
- Full-page exam experience with all questions shown vertically
- MCQ answer selection with negative marking
- Result analytics with score, rank, correct/wrong counts, and marks
- Read-only answer review with colored correct and incorrect options
- Hierarchical topic management
- Admin question creation
- Admin Book Maker for publishing multi-page books, notes, and slides with database MCQs and PDF export
- PostgreSQL-backed exam and question APIs
- Redis-backed real-time leaderboards

## Project structure

```text
backend/   Express + TypeScript API
devops/    Docker Compose, database schema, and Nginx configuration
frontend/  Flutter Web, Android, and iOS client
```

## Run the Flutter client

```powershell
cd frontend
flutter pub get
flutter run -d chrome
```

During local Chrome development, the Flutter client automatically connects to
the backend at `http://localhost:5000/api`. For a different backend URL, pass
it with `--dart-define=BIDDYAN_API_URL=https://example.com/api`. Production
web builds continue to use the `/api` reverse-proxy path by default.

If the backend is unavailable, the frontend uses local demo data. The login
screen provides Student and Admin account options. For the offline OTP flow,
use:

```text
123456
```

## Run the backend

```powershell
cd backend
npm install
npm run build
npm start
```

The API listens on port `5000` by default. For an existing database, apply
`devops/migrate-publications.sql`, `devops/migrate-exam-batch-payments.sql`,
`devops/migrate-book-documents.sql`,
`devops/migrate-viva-interviews.sql`, `devops/migrate-map-questions.sql`,
`devops/migrate-learning-content.sql`, `devops/migrate-knowledge-booster-content.sql`,
`devops/migrate-topic-videos.sql`, `devops/migrate-bookmarks.sql`, and
`devops/migrate-exam-batch-schedule-title.sql`,
`devops/migrate-exam-batch-exam-groups.sql`, and
`devops/migrate-exam-batch-open-access.sql` before starting the updated API.
The last migration also imports the existing Vocabulary, English Booster, and
Translation starter entries into Admin-managed content.
Mobile-wallet submissions remain pending until an admin verifies and approves them.

## Run the full stack with Docker

```powershell
docker compose -f devops/docker-compose.yml up --build
```

Configure database, Redis, and JWT values through environment variables in your
deployment environment. Never commit credentials or `.env` files.

## Validation

```powershell
cd frontend
flutter analyze
flutter test
```

## License

This project is currently maintained as a private application project.
