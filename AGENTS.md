<!-- studio-hub:project:start -->
## Studio Hub project configuration

- Use `$project-bootstrap` and the `project-admin` custom agent for project setup, ROADMAP starts, kit audits, and AI-configuration changes.
- Before a new task or ROADMAP stage, run a read-only gap analysis when the current skills or agents may be insufficient.
- Show the plan and reasons for every component before changing `.studio/`, `.agents/skills/`, `.codex/agents/`, or this managed block.
- Apply only the latest previewed plan after the user explicitly approves it in the current conversation. Natural confirmation is sufficient; the agent resolves and passes the exact plan ID internally. Never modify product code during bootstrap.
- Run the project's focused build, test, lint, or device checks before claiming completion; report checks that were not run.
<!-- studio-hub:project:end -->

## CHRONOS

- Проверяйте источники и лицензии. Условную геометрию отделяйте от документальных фактов. Не добавляйте инсценировки гибели людей и операционные детали.
- Сохраните работу по относительным путям в GitHub Pages. Не публикуйте локальные настройки Studio Hub.
- Перед выпуском выполните pnpm run build и pnpm test. Проверьте снимки на мобильных размерах, восстановление прогресса, звук и работу без сети.
