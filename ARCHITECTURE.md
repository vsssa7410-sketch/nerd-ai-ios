# ARCHITECTURE

SwiftUI, одна цель `NERD`. Состояние — `AppState` (`@Observable`).

```
NERDApp TabView
  ИИ        ContentView → AppState.send → BrainRouter
  Академия  AcademyView → LiveLessonView → Speaker + WhiteboardView
  Учёба     LearningView → LessonStore (UserDefaults)
  Студия    описание уже работающего PDF
  Профиль   SettingsView: ключ, модель, Qwen, характер
```

`BrainRouter.answer` принимает system prompt. Его дают `PersonalityMode` (чат) и текст урока (вопрос посреди лекции).

Озвучка: `AVSpeechSynthesizer`. Доля проговора берётся из `willSpeakRangeOfSpeechString`, не из `sleep`. Пауза останавливает синтезатор. «Продолжить» договаривает хвост фразы, схема продолжает с той же доли.

Офлайн-урок по пульпиту не ходит в сеть: текст, схема и проверка зашиты. Вопрос посреди урока, если его нет в локальном списке, идёт в текущий мозг с запретом выдумывать лечение и источники.
