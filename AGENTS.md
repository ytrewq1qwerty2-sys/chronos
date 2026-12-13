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

## Постоянное требование CHRONOS — Mobile First

- Основная платформа — нативная iOS. Используйте Godot 4 Mobile Renderer для сцены и визуальной приёмки. GitHub Pages с Web-экспортом Compatibility служит дополнительным каналом тестирования. Не жертвуйте мобильной версией ради компьютеров.
- Минимальный ориентир — iPhone 12, основной — iPhone 15/16 и новее. Цель — стабильные 30 FPS с дополнительным режимом 60 FPS. Измеряйте длительные сеансы на физических телефонах, включая нагрев, расход заряда и оперативной памяти. Результаты Mac и симулятора не доказывают производительность iPhone.
- Уменьшайте площадь уровня, сохраняя реализм. Нужны полноценные детальные модели, PBR, запечённое освещение, LOD, оптимизированные текстуры, инстансинг и адаптивное разрешение. Исключите стилизацию low poly.
- Каталог вертикальный, реконструкция горизонтальная. Управление движением и обзором одновременно двумя пальцами. Учитывайте Safe Area, Dynamic Island, доступность и разные размеры экрана. Следуйте актуальным принципам интерфейсов Apple.
- Перед выпуском проверьте сборку iOS в Xcode и готовность к TestFlight. Явно различайте проект Xcode, сборку без подписи, установленное приложение и опубликованный тест.
- Для каждой реконструкции самостоятельно ищите и визуально изучайте исторические фотографии, кадры хроники, архивы, карты и музейные коллекции. Ведите реестр лицензий и источников. Отделяйте факты от допущений. Сравнивайте материалы с реальными кадрами Godot Mobile и повторяйте проверку после правок.
