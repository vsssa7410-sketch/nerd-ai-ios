import SwiftUI

struct AcademyView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Университет → факультет → предмет") {
                    Text("Стоматологический факультет")
                    Text("Терапевтическая стоматология")
                    Text("Модуль: болезни пульпы")
                }
                Section("Живой урок") {
                    NavigationLink(PulpitisLesson.title) {
                        LiveLessonView()
                    }
                    Text("Схема рисуется по мере речи, не по таймеру. Можно поставить на паузу и перебить вопросом.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Остальные предметы") {
                    Text("Анатомия, гистология, фармакология и остальные курсы в программе есть как план. Материалы к ним ещё не собраны, поэтому кнопок запуска нет.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(NerdTheme.background)
            .navigationTitle("Академия")
        }
    }
}

struct LearningView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Пульпит") {
                    if let score = LessonStore.score {
                        Text("Последняя проверка: \(score)")
                    } else {
                        Text("Урок ещё не завершён. Проверка сохранится на телефоне.")
                    }
                }
                Section("Что уже считается") {
                    Text("Верные и неверные ответы короткой проверки урока. Интервальные повторения и полная статистика ещё не построены.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(NerdTheme.background)
            .navigationTitle("Учёба")
        }
    }
}

struct StudioView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Что уже работает") {
                    Text("PDF открывается во вкладке ИИ, скрепка внизу. Текст режется на фрагменты и идёт в ответы.")
                    Text("Долгое нажатие на скрепку собирает тест по загруженному PDF.")
                }
                Section("Чего здесь нет") {
                    Text("Автоматическая нарезка учебника на главы, карточки, клинические случаи и подкасты ещё не сделаны. Кнопки, которые ничего не создают, сюда не поставлены.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(NerdTheme.background)
            .navigationTitle("Студия")
        }
    }
}
