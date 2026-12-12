# ADR-006: екрани працюють через інтерфейси

- **Статус:** прийнято

## Контекст
Треба, щоб можна було замінити базу, джерело читань чи сховище налаштувань без переписування екранів. Ще треба тестувати без справжньої бази.

## Рішення
Для кожної залежності є абстрактний клас (інтерфейс), а реалізації обираються в одному місці, `lib/providers.dart`.

| Інтерфейс | Що робить | Реалізація |
|---|---|---|
| `TextsRepository` | тексти біблії | `SqfliteTextsRepository`, `CompositeTextsRepository` |
| `UserRepository` | цитати, нотатки, колекції | `SqfliteUserRepository` |
| `ReadingsSource` | читання дня | `UgccReadingsSource`, `FirstAvailableReadingsSource` |
| `SettingsStore` | прості налаштування | `PrefsSettingsStore` (тест: `MemorySettingsStore`) |
| `DailyAssetsSource` | свята і пул віршів | `BundledDailyAssets` |
| `TranslationCatalog` | список перекладів для завантаження | `BollsCatalog` |
| `DownloadedTexts` | завантажені переклади на телефоні | `SqfliteDownloads` |

Принципи SOLID, що тут застосовані: **D** (екрани залежать від абстракцій), **S** (кожен клас має одну роль), **O** (нове джерело читань додається без змін екранів), **I** (інтерфейси маленькі).

## Наслідки
- У тестах стоять фейки (`test/fakes.dart`).
- Залишились прямі зв'язки: Riverpod і моделі `Translation` та `BibleRef`.
