# API_DOCUMENTATION

Клиент ходит только туда, куда пользователь сам записал в Профиле.

`POST {baseURL}/chat/completions`

Тело: `model`, `messages` (system + история + user), `max_tokens`. Ключ: `Authorization: Bearer`, хранится в Keychain, сервис `NERD`, ключи `apiKey`, `baseURL`, `model`. В исходниках ключей нет.

Рабочий пример, который уже использовался на телефоне: база `https://api.groq.com/openai/v1`, модель `openai/gpt-oss-20b`.

Офлайн-модель качается один раз с Hugging Face (`mlx-community/Qwen3-1.7B-4bit`) и дальше читается из кэша приложения. Повторная кнопка не нужна, если кэш на месте.

Урок пульпита этот API не вызывает, пока студент не задаст вопрос вне зашитых ответов.
