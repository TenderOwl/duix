# План разработки retained-mode UI framework на Dart

Дата последнего обновления: 2026-12-26

Этот документ — основная точка восстановления контекста после перерыва. Перед продолжением работы сначала прочитать разделы «Текущее состояние», «Ближайшие задачи» и «Протокол продолжения после перерыва».

---

## 1. Цель проекта

Создать кроссплатформенный UI framework на Dart для Windows, macOS и Linux с:

- retained-mode деревом контролов;
- декларативным созданием исходной иерархии;
- постоянной идентичностью контролов;
- property system и bindings;
- routed events;
- measure/arrange layout;
- собственными self-drawn контролами;
- нативным backend на SDL3 и Skia;
- поддержкой HiDPI;
- последующей поддержкой accessibility, виртуализации и нативной интеграции.

Проект не должен превращаться в копию Flutter: не использовать `build()`, виртуальное дерево, reconciliation и пересоздание контролов при каждом обновлении.

---

## 2. Архитектурные принципы

### 2.1. Retained mode

- Контрол создаётся один раз и живёт, пока его явно не удалят из дерева.
- Изменение свойства не пересоздаёт контрол.
- `children.add()` и `children.removeAt()` изменяют существующее дерево.
- Состояние hover, pressed, focus, selection и text cursor принадлежит контролу.
- Обновления выполняются через invalidate, а не через rebuild.

### 2.2. Разделение уровней

```text
Dart application
  └── Application / Window
      └── UIElement / Control / Panel
          ├── properties / bindings
          ├── measure / arrange
          ├── routed events / focus
          └── render via DrawingContext
              └── NativeDrawingContext
                  └── Dart FFI
                      └── C ABI
                          ├── SDL3: окна, ввод, IME
                          └── Skia: CPU rendering и текст
```

### 2.3. Независимость публичного API от backend

- Публичные контролы не должны импортировать SDL3/Skia.
- Контролы используют `DrawingContext` и абстракцию текстовой раскладки.
- FFI-сущности не должны проникать в `UIElement`, `Control` и `Panel`.
- Допускается второй backend без изменения прикладного API.

### 2.4. Координаты

После исправления HiDPI использовать следующие определения:

- **physical pixels** — размер SDL backbuffer и Skia surface;
- **SDL window units** — координаты SDL, зависящие от платформы;
- **logical UI units** — координаты дерева контролов, layout и публичных свойств;
- `displayScale = SDL_GetWindowDisplayScale()`;
- `pixelDensity = SDL_GetWindowPixelDensity()`.

Преобразования:

```text
logical UI = SDL window units * pixelDensity / displayScale
SDL window units = logical UI * displayScale / pixelDensity
```

Skia canvas масштабируется через `displayScale`. Backbuffer создаётся по фактическому `SDL_GetWindowSizeInPixels()`.

---

## 3. Текущее состояние

### 3.1. Уже реализовано

- `Application`, `Window`, `WindowHost`;
- эргономичная точка входа: `runApp(window)` показывает окно, крутит его цикл событий до закрытия и освобождает native-хост; `Application.run` делает то же на своём хосте, а `NativeHost.runWindow` — цикл на уровне хоста;
- единое состояние виджета: `WidgetState` (enabled, hovered, pressed, focused) собирает флаги контрола в одно значение; базовый `Control` владеет press-состоянием (события pointer down/up, отмена при уходе указателя) и сообщает о релизе через `onReleased`, виджет только объявляет `handlesPointerPress`; `SemanticsState` контрола собирается из того же состояния;
- модель размеров GTK: `SizeRequest` (minimum + natural) — элемент сообщает, какого размера он хочет и какого ему нужно; `UIElement` мержит запрос, отдаёт desired = max(natural, minimum) в пределах доступного места, а `arrange` не сжимает элемент ниже минимума, если место есть; доступны `minimumSize`, `naturalSize`, `allocatedSize`; `TextBox` объявляет минимум 80×30 (вместо внутреннего пола на natural);
- `UIElement`, `Control`, `ContentControl`, `Panel`;
- отдельный виджет `ScrollBar`: свой контрол с полосой и бегунком, бегунок перетаскивается, клик по полосе листает на одну страницу, значение — свойство (`minimum`, `maximum`, `value`, `viewportSize`, `thickness`, `orientation`); `ScrollViewer` построен на двух таких контролах (`horizontalScrollBar`, `verticalScrollBar`) и больше не рисует полосы сам;
- модель выделения `SelectionModel`: одиночное и множественное выделение, текущий элемент и якорь диапазона, уведомления об изменениях, переходы клавиатурой (`moveSelection`, `selectFirst`, `selectLast`);
- popup-слой: `PopupLayer` (`lib/src/popup.dart`) и `Window.overlay` — слой окна поверх содержимого со своим layout и clip, перехватывает клики вне всплывающего окна, закрывается по Escape и возвращает фокус владельцу; размещение: снизу, сверху, слева, справа, у курсора, у области владельца;
- мост accessibility: дерево семантики окна уходит в native через `dui_window_set_accessibility_tree` — роли, имена, значения, состояния и границы; native хранит дерево плоским списком, у каждого узла индекс родителя; `SdlSkiaHost.nativeHandle(window)` даёт доступ к native-состоянию окна;
- шаблоны для любого контрола: `TemplatedControl` — базовый класс с механикой шаблона (создание, замена и освобождение persistent-поддерева, `templateRoot`, `hasTemplate`, хук `onTemplateReplacing`); `ContentControl extends TemplatedControl`; собственный контент виджета реализуется через `measureContentCore`/`arrangeContentCore`/`renderContentCore`/`hitTestContentCore`, чтобы шаблон нельзя было случайно перекрыть подкласом; focus ring рисует база (после контента, сверху), а не каждый виджет отдельно; типизированный шаблон живёт в конкретном классе, база хранит `ControlTemplate<dynamic>?`; своё template-свойство есть у `Button`, `Label`, `Border` и `ScrollBar` — у всего набора, который рисует свой вид;
- части шаблона (template parts): контрол отдаёт шаблону именованные части, а шаблон размещает их; содержимое контрола при этом не заменяется. `TemplatePart` (`lib/src/template_part.dart`) — это элемент дерева, который меряется, расставляется и рисуется через владельца (`measurePart`, `arrangePart`, `renderPart`, `hitTestPart`), поэтому рисует содержимое контрол, а шаблон решает только, где часть лежит. `TemplatedControl` держит реестр частей (`registerPart`, `part`, `templateParts`) и сам размещает, меряет и рисует те части, которые шаблон не разместил; части переживают замену шаблона. `TextBox` отдаёт часть `text` (текст, выделение, composition и caret рисует контрол), `ScrollViewer` — части `content`, `horizontalScrollBar` и `verticalScrollBar`;
- `Label`, `RichText`, `SelectableLabel`, `TextBox`, `TextArea`, `PasswordBox`, `CheckBox`, `RadioButton`, `RadioGroup`, `Button`, `Border`, `Box`, `StackPanel`, `DockPanel`, `Grid`, `WrapPanel`, `Canvas`, `UniformGrid`;
- переключатели: общее ядро `CheckableControl` (`lib/src/checkable.dart`) держит состояние, текст метки, клавиатуру и семантику, а `CheckBox` и `RadioButton` рисуют только свою метку; группа radio (`RadioGroup`) владеет выбором: значение отмеченной кнопки живёт в свойстве группы (его можно связать с моделью), группа — focus scope, стрелки ходят по кнопкам и ведут за собой фокус; кнопки вложенной группы belongят этой группе;
- флажок: `CheckBox` (`lib/src/checkbox.dart`) — два состояния, галочка и текст метки рядом. Состояние `isChecked` живёт в системе свойств, поэтому двусторонняя связь держит контрол и модель равными; клик и пробел переключают состояние; квадрат с галочкой стоит у начала контрола (левый край в left-to-right, правый в right-to-left), а текст метки — рядом с ним; выключенный контрол рисуется серым;
- focus ring флажков и кнопок radio рисуется вокруг самой метки (квадрата с
  галочкой или кружка с точкой), а не вокруг всего контрола: между кольцом и
  меткой остаётся зазор в один пиксель, текст метки в кольцо не входит, а у
  radio-кнопки кольцо круглое. Базовый `Control` дал для этого хуки
  `focusRingBounds` (где рисуется кольцо) и `defaultFocusRingShape` (какой
  формой); форма из шаблона по-прежнему имеет приоритет;
- ореол фокуса в стиле Mac OS X: кольцо умеет быть размытым контуром, который
  стоит снаружи границ контрола, — `Control.focusRingGlowProperty` задаёт
  размытие, `Control.focusRingWidthProperty` — толщину линии, а хук
  `focusRingRadius` отдаёт радиус скругления. Формы кольца: `rectangle`,
  `rounded` (по радиусу контрола), `capsule` и `ellipse`; кнопка, поле,
  список и флажок берут скругление своё, radio-кнопка и ползунок рисуют
  круг, переключатель — капсулу; форма из шаблона по-прежнему имеет
  приоритет;
- переключатель с анимацией: `Switch` (`lib/src/switch.dart`) — дорожка и
  бегунок, который едет по дорожке при смене состояния, и цвет дорожки,
  который меняется вместе с ним. Состояние `isChecked` живёт в системе
  свойств, поэтому двусторонняя связь держит контрол и модель равными;
  прогресс бегунка — свойство `progress`, а положение бегунка отдаёт
  `thumbRect`, чтобы шаблон мог нарисовать свой бегунок;
- анимация числа: `ValueAnimation` (`lib/src/animation.dart`) — число едет от
  одного значения к другому по таймеру Dart-событий, поэтому анимация идёт и
  в native backend, и в тестах. Easing задаётся функцией
  (`easeOutCubic` по умолчанию), слушатель получает новое значение на
  каждом тике, а сама анимация владеет своим таймером и должна быть
  остановлена вместе с владельцем;
- ползунок: `Slider` (`lib/src/slider.dart`) — дорожка и бегунок, который
  тянется за указателем и едет по дорожке клавишами. Значение живёт в
  системе свойств, поэтому двусторонняя связь держит контрол и модель
  равными; у ползунка есть диапазон (`minimum`, `maximum`), шаг (`step`)
  и направление (`orientation`), а значение всегда внутри диапазона и
  стоит на шаге;
- индикатор работы: `ProgressBar` (`lib/src/progress_bar.dart`) — дорожка,
  которая заливается на долю сделанного, и неопределённый режим, где
  сегмент едет по дорожке, пока длина задачи неизвестна. Доля сделанного —
  свойство `value` (от нуля до единицы), поэтому двусторонняя связь
  держит контрол и модель равными; сегмент едет на общем примитиве
  `ValueAnimation`, а его проход начинается заново;
- разделитель: `Separator` (`lib/src/separator.dart`) — тонкая линия между
  частями раскладки, нарисованная через `drawLine`. Линия бывает
  горизонтальной или вертикальной, а её толщина и цвет — свойства
  контрола; разделитель почти не занимает места в раскладке и только
  отделяет части друг от друга;
- ссылка: `Hyperlink` (`lib/src/hyperlink.dart`) — текст, который
  работает как ссылка: клик и клавиши Space и Enter активируют его,
  под указателем он берёт фокус, а подчёркивание стоит под базовой
  линией текста. Цвет текста — свойство `StateValue<Color>`, поэтому
  тема красит ссылку своим акцентным цветом и говорит, как она
  выглядит под указателем; своя роль в дереве семантики;
- контейнер с заголовком: `GroupBox` (`lib/src/group_box.dart`) — рамка
  вокруг содержимого и заголовок, который стоит на её верхнем краю и
  разрывает его. Заголовок и рамка — свойства со значением для каждого
  состояния контрола, а готовая тема Aqua даёт рамке скруглённые углы
  своего стиля; своя роль в дереве семантики;
- модель списка: `ListModel<T>` (`lib/src/list_model.dart`) — данные
  списка. Предметы лежат в модели, и она говорит об их изменениях:
  предмет добавлен, вставлен, заменён, убран или изменилось его
  содержимое. Модель отдаёт предмет по его номеру и следит за
  изменениями через слушателей. Отдельно модель говорит о предметах
  по одному: пришёл предмет или ушёл;
- модель фильтра: `FilterModel<T>` (`lib/src/filter_model.dart`) —
  модель поверх модели. Правило отбора прячет предметы, а модель
  переводит номер видимого предмета в номер предмета модели и обратно;
  изменения модели пересчитываются и рассказываются уже в номерах
  видимых предметов. Смена правила говорит, какие предметы стали
  видны и какие перестали;
- модель выделения едет за моделью: `SelectionModel.source` — источник
  предметов, за которым следует выделение. Когда предметы исходной
  модели меняются, выбранные предметы сдвигаются на свои места, а те,
  что исчезли, уходят из выделения;
- общий контракт сигналов: `ItemSignals<T>` (`lib/src/item_signals.dart`)
  — миксин для контролов с предметами. Он держит три сигнала: предмет
  кликнут, предмет выбран и предмет выбран двойным щелчком, и свойство
  `activateOnSingleClick`, которым выбор переносится на одиночный щелчок.
  Список и дерево стоят на этом контракте, поэтому программа настраивает
  поведение одинаково у обоих;
- список: `ListView` (`lib/src/list_view.dart`) — список предметов с
  цепочкой моделей: модель хранит предметы, модель фильтра — видимые,
  модель выделения — выбранные. Список показывает предметы модели
  фильтра, отмечает выбранные, берёт фокус, ходит по предметам
  стрелками и активирует выбранный предмет клавишами Space и Enter;
  `ListBox` — тот же список в рамке с фоном. Список стоит на общем
  контракте сигналов: щелчок выбирает предмет и говорит о нём, двойной
  щелчок выбирает предмет и говорит о нём отдельно;
- поле с выпадающим списком: `ComboBox` (`lib/src/combo_box.dart`) — поле,
  которое показывает выбранный предмет и открывает список предметов в
  popup-слое окна. Поле держит ту же цепочку моделей, что и список: модель
  предметов, модель фильтра и модель выделения. Клик, пробел и Enter
  открывают список, стрелки двигают выбор, Escape возвращает выбор к тому,
  что было выбрано до открытия, а клик по предмету выбирает его и закрывает
  список;
- меню: `Menu` (`lib/src/menu.dart`) — список пунктов, из которых выбирают.
  Пункт (`MenuItem`) показывает текст, текст горячей клавиши и галочку
  состояния, а разделитель отделяет группы пунктов. Меню держит фокус и
  ходит по пунктам стрелками и клавишами Home и End, Enter и пробел
  выбирают пункт, который стоит под указателем или который пришёл с
  клавиатуры;
- всплывающее меню: `PopupMenu` (`lib/src/popup_menu.dart`) — показывает меню
  в popup-слое окна: под элементом или в точке указателя. Контекстное меню
  (`ContextMenu`) принадлежит элементу и открывается по правой кнопке
  указателя;
- дерево: `TreeView` (`lib/src/tree_view.dart`) — дерево узлов, из которых
  выбирают. Узел (`TreeNode`, `lib/src/tree_node.dart`) держит значение и
  своих детей и знает свой уровень. Дерево показывает видимые узлы, а узел с
  детьми отмечен маркером: маркер открывает узел и закрывает его снова.
  Дерево держит фокус: стрелки ходят по видимым узлам, правая стрелка
  открывает узел, левая закрывает его или переходит к родителю, пробел
  открывает и закрывает узел, а Enter выбирает его. Дерево стоит на том же
  контракте сигналов и отдельно говорит, когда узел раскрылся и когда
  закрылся;
- пустое место: `Spacer` (`lib/src/spacer.dart`) — элемент, который не
  занимает места сам, но просит у контейнера остаток. Флаг
  `isExpanding` у элемента говорит контейнеру, что ребёнок берёт
  свободное место, а `StackPanel` делит остаток между такими детьми, и
  те, что стоят после разделителя, уезжают к краю панели;
- растяжение по осям, как в GTK: у элемента есть `expandsHorizontally` и
  `expandsVertically` — `hexpand` и `vexpand` GTK. Панель отдаёт свободное
  место только вдоль своей оси: горизонтальная `Box` или `StackPanel` смотрит
  на `expandsHorizontally`, вертикальная — на `expandsVertically`. Флаг
  `isExpanding` остался сокращением: он просит о свободном месте вдоль обеих
  осей и работает как раньше. Выравнивание (`horizontalAlignment` и
  `verticalAlignment`, по умолчанию `stretch`) — это `FILL` GTK: виджет
  занимает то место, которое дал ему родитель;
- картинка: `Image` (`lib/src/image.dart`) — контрол, который показывает
  картинку. Источник — это уже готовая картинка (`DecodedImageSource`),
  байты PNG (`PngImageSource`) или файл на диске (`FileImageSource`),
  который читает окно. Режим `ImageFit` решает, как картинка занимает
  свой прямоугольник: `contain`, `cover`, `fill`, `none` или `scaleDown`;
  `Icon` — та же картинка, но маленькая и в квадрате;
- векторная картинка: разборщик SVG на Dart (`lib/src/svg.dart`)
  разбирает разметку сам, без новых зависимостей: фигуры, контуры,
  группы, трансформации, цвета, `viewBox` и `use`. `parseSvg` отдаёт
  `SvgPicture` — картинку из фигур, которую `Image` рисует через уже
  готовый `drawPath`, поэтому вектор остаётся резким на любом масштабе
  экрана. Источник `SvgImageSource` отдаёт разметку, а файл с разметкой
  читается как файл с картинкой: контрол смотрит на содержимое файла;
- раскладка текста кэшируется в одном месте: `CachedTextLayout` (`lib/src/text_layout.dart`) переиспользует раскладку, пока не изменились текст, кегль, масштаб, направление и backend; её используют `Label`, `TextBox`, `TextArea` и `CheckBox`. Контролы, которые рисуют свой текст, берут раскладку через общий миксин `TextRendering` (`lib/src/text_rendering.dart`): он знает окно, backend и направление раскладки и освобождает раскладку вместе с контролом;
- многострочный ввод: общий каркас редактирования вынесен в `TextEditor` (`lib/src/text_editor.dart`) — буфер, команды, composition, мышь, IME, кэш раскладки и отрисовка; `TextBox` и `TextArea` делят его, а не копируют логику. `TextArea` (`lib/src/text_area.dart`) переносит текст по словам в ширину поля, владеет вертикальной полосой прокрутки (часть `verticalScrollBar`), вставляет перевод строки по Shift+Enter, ходит кареткой между строками стрелками вверх и вниз, а Home и End работают по логической строке; прокрутка следует за кареткой, пока пользователь не прокрутил текст сам;
- постоянное дерево и lifecycle mount/unmount;
- `DuiProperty`;
- `ObservableValue`;
- one-way и two-way bindings;
- routed events: direct/bubble/tunnel infrastructure; прямая стратегия отдаёт событие одному элементу и не обходит дерево, как это делает пузырь; окно говорит контролам, что указатель пришёл над ними и что ушёл, — события `pointerEnter` и `pointerLeave` идут прямо к контролу, у которого сменилось состояние «указатель сверху»; контроллеры событий (`EventController`) с фазами `capture`, `target` и `bubble`, как в GTK: контроллер прикрепляется к элементу или к окну и слышит событие в той фазе, которую назвал; контроллер перетаскивания (`DragController`) ведёт указатель, пока кнопка нажата, и говорит о начале, движении, конце и отмене перетаскивания; захват указателя переехал с `Control` на `UIElement`, поэтому держать указатель может любой элемент; контроллер движения указателя (`MotionController`) говорит, когда указатель пришёл над элементом и когда ушёл, и насколько указатель прошёл; указатель приходит над любым элементом, а не только над контролом, — окно считает путь указателя до корня дерева, и фаза каждого события может быть названа отдельно (`EventController.phaseOf`);
- жесты GTK: `GestureController` — база жеста, который следит за нажатием и узнаёт форму (щелчок, перетаскивание, свайп), а `GestureGroup` — группа жестов, которые соревнуются за указатель: кто первым узнал форму, забирает последовательность, а остальные отменяются; жест говорит о себе фазами `begin`, `update`, `end` и `cancel`, а состояние жеста — `none`, `claimed` и `denied`; готовые жесты: `ClickGesture` (форма узнаётся при отпускании), `DragGesture` (порог 4 пикселя) и `SwipeGesture` (40 пикселей и 0.5 точки в миллисекунду);
- measure/arrange/render;
- базовые invalidate-флаги;
- hit testing;
- focus на уровне одиночного контрола;
- `RecordingDrawingContext` для тестов;
- графика слоя: `Path` (`moveTo`, `lineTo`, `quadTo`, `cubicTo`, `close`, `addRect`, `addRoundedRect`), `DrawingContext.drawPath`, прозрачность `Paint.opacity`, режимы наложения `Paint.blendMode`, тень `Paint.shadow`, линейный градиент `Paint.gradient` и ореол `Paint.glow`; native ABI версии 8: paint передаётся структурой `DuiPaint`, путь — списком команд `DuiPathCommand`;
- C ABI с opaque handles;
- Dart FFI loader и typed bindings;
- `SdlSkiaHost`;
- SDL3-окна и события;
- Skia CPU surface и SDL streaming texture;
- цвет фона `Window.background`;
- корректный HiDPI через `SDL_GetWindowDisplayScale()`;
- преобразование координат ввода и layout для Windows/macOS/Linux;
- bootstrap `tools/bootstrap_native.py`;
- закреплённые SDL3 3.4.20 и Skia `chrome/m148`;
- SkParagraph со SkShaper, SkUnicode, HarfBuzz и ICU в нативной сборке;
- нативный пример `example/native_counter.dart`;
- native smoke-пример `example/native_smoke.dart` и команда `--smoke`;
- Paragraph smoke с ASCII и кириллицей, автоматически запускаемый bootstrap;
- отключаемые native diagnostics: scale, logical/physical size, render/present counters;
- отдельные C ABI-тесты и задокументированная однопоточная модель вызовов;
- backend-independent `TextLayout`, `TextLayoutFactory` и `TextLayoutOptions`;
- opaque `DuiTextLayout` и C ABI для create/destroy, measure, draw, hit test, caret и selection;
- Dart FFI bindings для native text layout с UTF-16 offsets и caller-owned output buffers;
- `NativeTextLayoutFactory` поверх SkParagraph и `HeadlessTextLayoutFactory` для unit-тестов;
- `Label` использует кэшированный `TextLayout` для measurement и drawing, освобождает его при замене и unmount;
- Unicode/HiDPI-матрица native text layout с проверками measurement, hit test, caret, selection и масштабов 1.0/1.25/1.5/2.0;
- интерактивная галерея `example/native_text_gallery.dart` с автоматическим smoke-режимом;
- интерактивный пример `example/native_textbox.dart` с тремя полями, Unicode, two-way binding preview, mouse/keyboard/clipboard/IME подсказками и smoke-режимом;
- `TextBox` получает focus по primary pointer down, устанавливает caret через `TextLayout.hitTest()` и выделяет текст перетаскиванием;
- backend-independent pointer capture в `Window` маршрутизирует move/up захваченному контролу, включая координаты за его границами; capture освобождается при primary up, focus loss и unmount;
- `DrawingContext` поддерживает вложенные `pushClipRect`/`popClip`; native backend реализует их через Skia save/clipRect/restore;
- `TextBox` обрезает текст и decoration по content bounds, подсвечивает обычный selection и рисует caret у focused collapsed selection;
- `TextBuffer` и `TextSelection` с UTF-16 offsets, selection anchor/active end, проверкой диапазонов и командами редактирования;
- `TextBox` вставляет text input в caret, заменяет selection и синхронизирует текст с two-way binding;
- SDL text input lifecycle: Start/Stop при focus, TextLayout-based input area/caret, cleanup при unmount/close;
- routed key-down с Shift/Ctrl/Cmd modifiers, команды навигации и редактирования `TextBox`, включая word navigation и selection;
- backend-independent `ClipboardHandler` и SDL clipboard с UTF-8 copy/cut/paste; дополнительный native MIME API копирует наборы форматов, поддерживает binary/empty payloads и сохраняет прежний text API;
- `SDL_EVENT_TEXT_EDITING` проходит через C ABI, Dart FFI и `Window` в focused `TextBox`; composition selection передаётся в UTF-16 offsets;
- `TextBox` хранит composition text/range отдельно от подтверждённого `TextBuffer`, рисует composition через кэшированный `TextLayout` с подчёркиванием и подсветкой активного диапазона;
- промежуточная composition не изменяет `text` и two-way binding; подтверждение через text input заменяет selection и обновляет модель;
- `Button` и `TextBox` рисуют focus ring только при активном focus: сплошное
  кольцо внутри своих bounds по умолчанию, а ореол Mac OS X (размытый
  контур снаружи) — по свойству `focusRingGlow`;
- `Button` активируется по Space/Enter через routed key-down и помечает событие обработанным;
- `KeyEventArgs` содержит physical SDL scancode и layout-dependent logical SDL keycode;
- `SdlSkiaHost.presentWindow()` пропускает render/present для закрытого, невидимого или не имеющего scheduled frame окна;
- native-окно создаётся скрытым и показывается вместе с первым кадром: `dui_window_present` показывает окно после первой успешной отрисовки, поэтому пустое окно системы с его собственным фоном и размером не появляется на экране;
- ABI `dui_native` версии 7: добавлена `dui_window_is_visible()`, которая отдаёт, на экране ли окно, и `SdlSkiaHost.isOnScreen()`, которая спрашивает то же самое об окне программы;
- `FrameScheduler` объединяет invalidate, отделяет защищённый от рекурсии layout pass от paint и сохраняет invalidate, поступивший во время paint, для следующего кадра;
- C ABI и Dart FFI поддерживают `dui_host_wait_event`/`waitForEvent()` и `dui_host_wake_up`; SDL user event пробуждает очередь при новом scheduled frame;
- SDL event watch синхронно вызывает native→Dart live-resize callback на host thread для `RESIZED`, `PIXEL_SIZE_CHANGED` и live `EXPOSED`; `SdlSkiaHost` обновляет logical size и выполняет render/present внутри модального resize, не дожидаясь возврата главного цикла;
- перед native present сбрасываются SDL renderer viewport и clip rect, чтобы прежние размеры не обрезали увеличенный backbuffer;
- интерактивные примеры используют wait с пределом 16 мс и уступают Dart event loop, поэтому Timer/Future invalidate обрабатываются без постоянного render/present;
- SDL renderer создаётся с включённым VSync;
- diagnostics включают `scheduled`, `layout`, `painted`, `presented` и семплируемый `fps`;
- при `--diagnostics` native host рисует поверх UI полупрозрачный FPS overlay в правом верхнем углу; частота считается по фактическим present за интервалы около 500 мс без дополнительных кадров в idle;
- `example/native_frame_benchmark.dart` измеряет process CPU на Windows через `GetProcessTimes`, idle counters и latency async invalidate→present;
- `UIElement` поддерживает min/max width/height, margin, horizontal/vertical alignment, раздельные `desiredSize`, `arrangedSize` и `bounds`;
- `StackPanel` измеряет детей с бесконечным главным направлением; measure cache учитывает изменение available constraints;
- `Box` раскладывает детей в ряд или в столбец по образцу `GtkBox`: `orientation`, `spacing`, `homogeneous`, поля `margins` и по сторонам, методы `append`, `prepend`, `appendAfter`, `remove` и `reorderAfter`; у `ElementChildrenList` появились `insert` и `moveTo`, который переставляет ребёнка без размонтирования;
- `DockPanel` поддерживает attached `Dock.left/top/right/bottom`, последовательное уменьшение remaining rect и `lastChildFill` для последнего видимого ребёнка;
- `Grid` поддерживает Auto/Pixel/weighted Star tracks, наблюдаемые row/column definitions, attached row/column и rowSpan/columnSpan, spacing и physical-pixel rounding границ;
- `ScrollViewer` поддерживает viewport/extent, двунаправленные offsets, Auto/Hidden/Visible/Disabled scrollbars, mouse wheel, keyboard scrolling, pointer capture для thumbs и clipping при render/hit test;
- `ObservableCollection<T>` публикует точечные add/insert/remove/replace/move/reset-события, поддерживает отмену подписки и идемпотентный dispose;
- `ItemsControl<T>` создаёт persistent children через `ItemTemplate<T>`, передаёт item в `dataContext`, переиспользует элементы по `ItemKeySelector<T>` и корректно unmount удаляет;
- `VirtualizingStackPanel<T>` материализует только видимый диапазон с buffer, поддерживает estimated extent, измеренную переменную высоту и очистку focus при recycling;
- `example/native_items_control.dart` демонстрирует 100 000 строк и автоматический smoke с прокруткой к середине и концу;
- `BindingSubscription.cancel()` сохраняет последнее синхронизированное значение как локальное только при отсутствии явного local поверх binding; subscription сообщает property/mode/isCancelled;
- `PropertyOwner.dispose()` идемпотентно отменяет bindings, запрещает дальнейшие `bind()`/`setValue()` и интегрирован с `ItemsControl.dispose()`;
- two-way writes подавляют reentrant duplicates и синхронизируются даже без callback notification; `BindingException` сообщает property, operation и cause;
- value layers с приоритетом `default < inherited < style < binding < local < animation`, ручные set/clear API и `PropertyOwner.getValueSource()`;
- one-way local маскирует binding без отписки, а `clearLocalValue()` восстанавливает актуальное binding value; constructor defaults не блокируют style/inherited;
- `UIElement.dataContextProperty` автоматически наследуется по logical tree, обновляет descendants при изменениях и reparenting; local/binding layers сохраняют обычные приоритеты;
- типобезопасные `dataContextAs<T>()` и `requireDataContext<T>()` без строковых paths, reflection и кодогенерации;
- generic `Style<TOwner>` и `DuiSetter<TOwner, T>` применяются через style layer с сохранением local/binding приоритетов;
- `ControlTemplate<Button>` создаёт persistent visual subtree, `ContentPresenter` сохраняет и обновляет исходный content, typed `PropertyBinding`/`MappedBinding` реагируют без rebuild; `focusRingShape` выбирает прямоугольный или капсульный focus ring;
- `Button.isPressedProperty` и `Control.isPointerOverProperty` доступны шаблонам; Window обновляет hover по logical path, template replacement освобождает bindings старого subtree, а input/focus ring сохраняются;
- `Border.colorProperty`/`paddingProperty` поддерживают styles и bindings; `example/native_aqua_button.dart` демонстрирует named Aqua style, persistent template с hover/pressed, капсульную форму, внутреннюю светлую кромку, верхний глянцевый блик и капсульный focus ring;
- `DrawingContext.drawRoundedRect()` поддерживает fill/stroke в recording renderer и native Skia backend через `dui_draw_rounded_rect`;
- публичный backend-independent clipboard: `Window`/`WindowHost.writeClipboardData()`, `hasClipboardData()`, `readClipboardData()` с `Uint8List`, `readClipboardMimeTypes()`, `clearClipboard()`, `ClipboardMimeTypes.plainText/html` и native adapter через `ClipboardHandler`;
- standalone backend-independent `FileDialog(handler)` хранит `title`, `initialDirectory` и typed `filters` в свойствах; `showOpen([Window? parent])` принимает только optional parent. Возвращается один файл или `null` при отмене, native errors становятся `StateError`; совместимый `Window`/`WindowHost.showOpenFileDialog()` сохранён. Windows использует системный `IFileOpenDialog`, Linux — `GtkFileDialog` (GTK 4.10+, пока без GTK parent), macOS — `NSOpenPanel` с parent sheet; возвращаемый UTF-8 path имеет явное native ownership;
- `TextBox` измеряется по реальным метрикам `TextLayout`: desired size = ширина/высота раскладки + content padding (16 по горизонтали, 8 по вертикали), минимальный размер 80×30; добавлено свойство `fontSize` (по умолчанию 14), влияющее на measure и paint;
- измерение `TextBox` клампится к available width и больше не бросает `ArgumentError` на узком контейнере (прежняя оценка `clamp(80, available)` падала при available width меньше 80);
- у `TextBox` раздельные кэши раскладки для measure и render: IME composition не вытесняет раскладку, используемую для измерения, а в steady state создаётся одна native-раскладка;
- native clipboard-тесты помечены тегом `clipboard` (объявлен в `dart_test.yaml`), поэтому их можно исключать через `dart test --exclude-tags clipboard`, когда системный clipboard занят другим процессом;
- legacy `DrawingContext.drawText()` в native backend рисует через SkParagraph shaping: native `dui_draw_text` возвращает логическую ширину нарисованного текста и использует тот же `create_paragraph`, что и `dui_text_layout_create`; шрифт, unicode и font-collection переиспользуются между вызовами, раскладка кэшируется на окне;
- ABI `dui_native` версии 3: `dui_draw_rect` принимает ширину обводки, добавлена `dui_draw_line` (прямая с обводкой), `dui_abi_version()` возвращает 3;
- графика: `Paint` получил `strokeWidth` (0 — заливка, положительное значение — обводка контура), `DrawingContext` получил `drawLine(from, to, paint)`, а `drawRect`/`drawRoundedRect` берут ширину обводки из paint; capsule focus ring рисуется обводкой, прямоугольный — четырьмя залитыми полосами;
- растровое изображение: `ImageFactory` декодирует PNG в `DrawableImage`, `DrawingContext.drawImage(image, rect, paint)` рисует его; native backend читает пиксели через Skia (`SkImages::DeferredFromEncodedData`), `SdlSkiaHost.imageFactory` отдаёт фабрику; добавлен `Image` API в `lib/src/image.dart`;
- исправлен paint-range в `dui_text_layout_draw`: foreground paint задаётся в UTF-16 offsets, а не в UTF-8 байтах;
- `UIElement.dispose()` освобождает элемент и всё его поддерево: отсоединяет от родителя, размонтирует, освобождает потомков и собственные ресурсы, отменяет bindings. Повторный вызов безопасен, а disposed-элемент больше нельзя смонтировать или изменить;
- `UIElement.onDisposed()` — хук для собственных ресурсов контрола; `Label` и `TextBox` освобождают в нём native-раскладки;
- `UIElement.removeChild(child)` — единая точка удаления ребёнка, переопределена в `Panel`, `ContentControl` и `ItemsControl`;
- `Window.dispose()` освобождает дерево контента; `close()` по-прежнему контент не уничтожает, поэтому окно можно переоткрыть;
- `mountTo(null)` идемпотентен и больше не вызывает `onUnmounted()` повторно; монтирование disposed-элемента в окно и добавление его в панель бросают `StateError`;
- `ItemsControl` использует единый флаг disposed из `PropertyOwner` и освобождает контейнеры при dispose;
- native clipboard-тесты помечены тегом `clipboard`, тесты с native-библиотекой — тегом `native` (оба объявлены в `dart_test.yaml`); теги навешиваются на первый импорт файла, как их разбирает package:test;
- CI в `.github/workflows/ci.yml`: job `dart` на Windows/macOS/Linux (pub get, format-check, analyze, `dart test --exclude-tags clipboard,native`) и best-effort job `native` на Windows/Linux (сборка SDL3+Skia из исходников, native-тесты и smoke, `continue-on-error`, запуск по расписанию и вручную);
- backend-independent семантика: `SemanticsRole`, `SemanticsState`, `SemanticsNode` и `SemanticsTree`; дерево строится по требованию из дерева контролов и снимает role, name, value, state, bounds и выделение текста;
- элементы без роли плоско сворачиваются (их дети поднимаются к родителю), а контрол с именем забирает имя своего label-контента, чтобы текст не дублировался;
- `Window.semanticsTree` — снимок семантики дерева контента; фокус и выделение читаются в момент построения, поэтому снимок всегда актуален;
- `Label` → label, `Button` → button (с pressed), `TextBox` → textBox (value, editable, выделение), `ItemsControl` → list, `ContentControl` берёт имя из своего контента;
- native-библиотека ищется сначала в каталоге исполняемого файла (`Platform.resolvedExecutable`), потом по `DUI_NATIVE_LIBRARY` и по абсолютному пути: упакованное приложение кладёт библиотеку рядом с exe;
- install-правила CMake: библиотека уходит в `bin/` (Windows) или `lib/` (Unix), `icudtl.dat` ставится рядом с ней же, `INSTALL_RPATH "$ORIGIN"` на Linux, install name `@rpath` и `@executable_path;@loader_path;@executable_path/../Frameworks` на macOS;
- `tools/package.py`: ставит библиотеку через CMake install-правила, разбирает runtime-зависимости (PE import table / `ldd` / `otool -L`), делит их на системные и private, собирает бандл `build/release/dui_native-<version>-<platform>-<arch>/` с `manifest.json` и sha256 каждого файла;
- архив бандла воспроизводим: фиксированные timestamps и отсортированные записи дают одинаковый sha256 при повторных прогонах;
- `tool/verify_native.dart` — AOT-программа, которая грузит библиотеку из каталога рядом с exe и шейпит Unicode-текст, доказывая, что ICU-данные найдены рядом с библиотекой;
- CI native job запускает `python tools/package.py`, а workflow получил `setup-python` (на ubuntu-раннере нет команды `python`);
- тест `test/native_packaging_test.dart`: порядок поиска библиотеки и раскладка install-дерева;
- автоматизация ScrollViewer: native-тест `test/native_scroll_viewer_test.dart` прогоняет drag полосы прокрутки, клавиатурную прокрутку и клик по треку через публичные `dispatchPointerDown/Move/Up` и `dispatchKeyDown` на реальном native backend;
- native smoke `example/native_scroll_viewer.dart --smoke` проверяет то же: drag до конца и обратно с клампингом, клик по треку, клавиши `down`/`end`/`home`;
- `dart_test.yaml` задаёт `concurrency: 1`: native-тесты создают host, а host в процессе может быть только один, поэтому файлы идут последовательно (тестовые файлы маленькие, suite занимает секунды);
- native-слой сериализует все обращения к SDL process-wide рекурсивным мьютексом: изоляты Dart работают в своих OS-потоках, а SDL не потокобезопасен;
- native-библиотека ищется внутри установленного пакета (`native/bin/<платформа>-<архитектура>/`): путь пакета определяется через `Isolate.resolvePackageUri`, поэтому приложение, запущенное из исходников, находит библиотеку без сборки;
- `NativeBindings.libraryPath` показывает, откуда реально загрузилась библиотека — это первое, что стоит смотреть при ошибке загрузки;
- скомпилированный исполняемый файл не хранит конфигурацию пакетов, поэтому рядом с ним библиотеку копирует исполняемый файл пакета `duix:setup_native`;
- `tools/package.py --dist` собирает папку дистрибуции пакета: исходники, `bin/setup_native.dart` и нативные библиотеки всех платформ из staging-каталога `build/dist/<платформа>-<архитектура>/`; публикация — `dart pub publish --directory ../duix-publish`. Папка лежит вне репозитория, потому что pub прячет всё, что скрыто правилами `.gitignore` репозитория;
- README с quick start: `dart create myapp && cd myapp`, `dart pub add duix`, минимальное приложение, порядок поиска библиотеки, сборка из исходников, публикация и ограничения;
- в процессе разрешён только один native host: SDL имеет одну глобальную очередь событий, поэтому второй host забрал бы события первого; второй host получает явную ошибку вместо тихой поломки;
- видеоподсистема SDL живёт до конца процесса: `SDL_Quit()` при разрушении host рвал подсистему под окном другого изолята, а повторная инициализация SDL после `SDL_Quit` ненадёжна;
- направление раскладки (`FlowDirection`): наследуемое свойство дерева (`UIElement.flowDirection`), логическое выравнивание (`start`/`end`) и зеркалирование раскладки — горизонтальная панель, док, текст в поле, полосы прокрутки и содержимое вьюпорта; направление окна достаётся его содержимому, а собственное значение элемента важнее наследованного;
- направление абзаца в native backend: `DuiTextLayoutOptions` получил поле
  `direction` (0 — left-to-right, 1 — right-to-left), native ставит
  `SkParagraph::setTextDirection`, поэтому порядок прогонов внутри строки
  задаёт направление абзаца, а сами прогоны сохраняют свой порядок;
- обрезка текста (`Ellipsize`): наследуемое свойство дерева (`UIElement.ellipsize`) со значениями `none`, `start`, `middle` и `end` — как `GtkEllipsizeMode` в GTK; текст, что не влезает в комнату, режется по первой строке и укорачивается до одной строки, а «…» (U+2026) встаёт на место отрезанной части; значение кнопки достаётся её метке, а своё значение метки важнее наследованного;
- обрезка текста в native backend: `DuiTextLayoutOptions` получил поле `ellipsize` (0 — без обрезки, 1 — в начале, 2 — в середине, 3 — в конце), native режет текст по кластерам SkParagraph, поэтому срез не рвёт буквы; native ABI версии 11;
- пресс потомка: `UIElement.takesPressOfChildren` — контейнер, который отвечает на пресс своих детей (список, дерево), объявляет это, и жест или контроллер перетаскивания, висящие на контейнере, начинаются на прессе потомка; пресс контрола, который отвечает на пресс сам (кнопка, поле, поле с выпадающим списком), принадлежит ему, а не списку;
- указатель списка и дерева на новой системе событий: миксин `ItemPointer<T>` (`lib/src/item_pointer.dart`) даёт контролу с предметами жест щелчка и контроллер движения указателя; нажатие выбирает строку под указателем, отпускание говорит о щелчке, а строка под указателем подсвечивается (`hoverColor` у списка и дерева, CSS-свойство `hover-color`);
- наложение (`Overlay`, `lib/src/overlay.dart`): контейнер по образцу `GtkOverlay` — первый потомок занимает всю область, остальные лежат поверх него; наложение держит свой размер и стоит там, куда говорит его выравнивание (`addOverlay` с `horizontal` и `vertical`), а по умолчанию стоит в начале области, у её верха; наложения меряются по общей комнате, рисуются поверх главного потомка, и hit-test доходит до них раньше;
- тост (`Toast`, `lib/src/toast.dart`): короткое уведомление по образцу `AdwToast` — карточка с заголовком, необязательным описанием и необязательной кнопкой действия; карточка рисует тело, рамку и тень темы, кнопка действия — настоящая кнопка набора, а знак в конце карточки закрывает тост; у тоста есть время (`timeout`, пять секунд по умолчанию) и приоритет (`priority`: `ToastPriority.normal` по умолчанию, `ToastPriority.high` — тост приходит сразу), а нулевое время означает, что тост лежит, пока его не уберут;
- слой тостов (`ToastOverlay`, `lib/src/toast.dart`): контейнер по образцу `AdwToastOverlay` — держит содержимое окна и показывает тосты поверх него стопкой: новый тост встаёт вниз, а те, что были раньше, поднимаются над ним, так что на экране видно несколько тостов сразу (`maxVisibleToasts`, три по умолчанию, `stackGap` — зазор между тостами стопки); тост, что пришёл, когда стопка полна, ждёт в очереди, а очередь идёт дальше, когда место освобождается; тост с высоким приоритетом приходит сразу и занимает место самого старого тоста стопки, а тот ждёт в очереди; тост выезжает снизу (300 мс, `easeOutCubic`) и уходит так же, стоит внизу области в середине и держит отступ от края, а Escape убирает новейший тост стопки; содержимое под тостами не теряет своей комнаты, потому что тосты меряются и раскладываются отдельно;
- темирование: `StateValue<T>` — значение, которое зависит от состояния контрола (обычное, под указателем, под нажатой кнопкой, в фокусе, запрещённое); `Theme` — набор стилей и токенов, `ThemeToken<T>` — именованное значение темы, о котором говорят программа и пакет темы;
- тема наследуется по дереву: `UIElement.theme` — наследуемое свойство, `Window.theme` — тема окна, `Application.theme` — тема программы, которая достаётся окну без темы; `Theme.parent` продолжает тему, а стиль темы, который пришёл позже, перекрывает стиль, который пришёл раньше;
- неявные стили: стиль темы применяется к каждому контролу своего типа и пишет значения в отдельный слой `implicit` — он ниже стиля самого контрола и его собственного значения, но выше наследуемого; смена темы пересобирает значения и снимает те стили, которых в новой теме нет;
- визуальные свойства на состояние: `Button.background`, `CheckBox.boxFillColor`, `CheckBox.boxBorderColor`, `CheckBox.checkMarkColor`, `Switch.trackOnColor`, `Switch.trackOffColor`, `Switch.trackBorderColor` и `Switch.thumbColor` — каждое держит цвет в каждом состоянии контрола;
- темирование второго шага: цвет текста стал состоянием, а не одним цветом, — `Label.color`, `CheckBox.color`, `Switch.color` и `RadioButton.color` держат `StateValue<Color>`, у каждого контрола есть геттер `resolved...` с цветом под текущее состояние; цвет круга и точки radio-кнопки (`RadioButton.circleColor`, `RadioButton.dotColor`) и цвета ползунка (`Slider.trackColor`, `Slider.accentColor`, `Slider.thumbColor`) стали свойствами вместо констант;
- темирование третьего шага: `Border.color` и `Separator.color` держат `StateValue<Color>`, у индикатора работы появились свойства `ProgressBar.trackColorProperty` и `ProgressBar.accentColorProperty`, у полосы прокрутки — `ScrollBar.trackColorProperty` и `ScrollBar.thumbColorProperty`; цвета дорожки и бегунка полосы прокрутки были зашиты прямо в отрисовку, теперь это свойства;
- темирование четвёртого шага: поля ввода получили свои цвета — у `TextBox` и `TextArea` по шесть свойств (`colorProperty`, `backgroundProperty`, `selectionColorProperty`, `caretColorProperty`, `compositionColorProperty`, `compositionUnderlineColorProperty`) с типом `StateValue<Color>`; общее ядро `TextEditor` хранит их и отдаёт геттеры `resolved...`, а заливка поля, текст, выделение, каретка и набор IME берутся из них;
- темирование пятого шага: фон окна стал свойством — `Window.background` держит `StateValue<Color>`, окно стало владельцем свойств, а стиль темы `Style<Window>` красит само окно; цвет, который задала программа, сильнее стиля темы, а тема без такого стиля снимает прежний фон;
- форма рамки и флажка: у рамки появились `cornerRadiusProperty`, `borderColorProperty` и `borderWidthProperty`, у флажка — `boxRadiusProperty` и `boxBorderWidthProperty`; темы Aqua красят ими рамку и флажок, и вид набора становится цельным;
- свойства формы: у кнопки, однострочного поля и многострочного поля появились `cornerRadiusProperty`, `borderColorProperty` и `borderWidthProperty` — радиус углов, цвет обводки и её толщина; тема красит форму так же, как цвета, а готовые темы Aqua дают кнопке и полям скруглённые углы и тонкую рамку;
- готовые темы: в пакете лежат две темы в стиле Mac OS X Jaguar — `aquaLightTheme` рисует вид Jaguar, `aquaDarkTheme` — вид Graphite, плюс `aquaTheme(isDark: ...)` для выбора темы по режиму и токен `aquaAccentToken` с акцентным цветом темы; обе темы красят весь набор: градиент тела и блик, ореол фокуса вокруг контрола, стрелки полосы прокрутки в одном конце и пульсирующую кнопку по умолчанию; цвет кольца фокуса стал свойством (`Control.focusRingColorProperty`), поэтому тема красит и кольцо;
- вид контрола: `ControlLook` (`lib/src/control_look.dart`) — градиент заливки, блик на верхней половине тела и тень под ним; вид держит `StateValue<ControlLook>`, поэтому он зависит от состояния контрола; свойство вида принадлежит самому контролу (`Button.lookProperty`, `CheckBox.lookProperty`, `Slider.lookProperty` и так далее), а общий доступ даёт миксин `ControlLookMixin<T>`: тема пишет вид каждого контрола через стиль его типа, потому что свойство базового класса нельзя писать в стиль подкласса; если у вида есть градиент — он заменяет цвет заливки, иначе контрол сохраняет свой цвет; вид принимают кнопка, флажок, radio-кнопка, переключатель, ползунок, индикатор и рамка — тело, бегунок, заполненная часть или заливка, поле ввода и рамка листа, меню и список строк; тень вида заменяет тень самого контрола;
- полоса прокрутки со стрелками Mac OS X: `ScrollBar.showsArrows` ставит обе стрелки в один конец — внизу у вертикальной и справа у горизонтальной (Apple Carbon вели это в `kThemeScrollBarArrowsLowerRight`); клик по стрелке листает на одну строку (`ScrollBar.lineStep`), удержание стрелки листает повторно, а большой палец не доходит до стрелок;
- кнопка по умолчанию: `Button.isDefault` обовязывает кнопку пульсироваться, как кнопка по умолчанию Mac OS X, а клавиша Return берёт её, даже если фокус стоит где-то; цвет кнопки по умолчанию — `Button.defaultButtonBackground`, время пульса — `Button.pulseDuration`; окно `Window.defaultButton` ищет кнопку по умолчанию; кнопка по умолчанию красит своим цветом: градиент вида скрыл бы её, поэтому `ControlLook.withColor` строит градиент от цвета кнопки и пульс виден;
- radio-кнопка заливает круг: `RadioButton.circleFillColor` — заливка круга, а контур и точка остаются своими цветами;
- повреждённая область окна: окно помнит, какая часть окна изменилась, и рисует только её — `Window.addPaintDamage` и `Window.addFullDamage` копят область, `Window.takePaintDamage` отдаёт её кадру, а `UIElement.render` не рисует контрол, который стоит вне области; область шире контрола на `UIElement.damageMargin` (24 пикселя) и на `UIElement.paintMargin` самого контрола, потому что тень и ореол рисуются за его границами; всё окно рисуется при смене темы, при смене содержимого окна, при изменении вёрстки и при открытом popup;
- кэш растеризованного вида: окно помнит пиксели фигуры, у которой есть градиент, тень или ореол, и кладёт их обратно на место фигуры, поэтому кадр не рисует такую фигуру заново; ключ кэша — вид фигуры, её размер, радиусы, все поля `DuiPaint` (цвет, обводка, прозрачность, режим наложения, тень, ореол, градиент со стопами) и масштаб содержимого окна; место фигуры в ключ не входит: тень и ореол рисуются рядом с фигурой, поэтому картинка фигуры не зависит от её места, и фигура, что переехала на целое число пикселей, берёт те же пиксели; дробная часть места фигуры в ключе есть — от неё зависит сглаживание краёв; градиент держит своё место рядом с фигурой, поэтому в ключе лежит место градиента рядом с фигурой, а не место фигуры, и картинка фигуры одна и та же, где бы фигура ни стояла; простые заливки не кэшируются; режим наложения, отличный от обычного, тоже не кэшируется: такая фигура смешивает себя с пикселями под собой; кэш живёт в окне, ограничен 512 записями и бюджетом пикселей, что растёт вместе с окном (4 млн пикселей — пол для малого окна, вдвое больше окна — для большого), и очищается при смене масштаба окна, но переживает пересоздание поверхности; картинка фигуры может быть больше окна: карточка во всю ширину окна рисует те же пиксели в каждом кадре, и её картинка стоит того, чтобы её держать; когда кэш переполняется, из него выпадает тот рисунок, что нужен меньше всех, а не весь кэш сразу, — иначе движущаяся фигура (ручка полосы прокрутки) вытесняла бы рисунки остальных фигур; фигура, что не влезает в бюджет кэша, рисуется сразу, и картинка её не делается: пустая работа не нужна; окно держит флаг `cacheEnabled`, а native ABI вырос до 10 (`dui_window_read_pixels`, `dui_window_set_cache_enabled`) и до 12 (`dui_window_shape_cache_stats` — счётчики кэша: сколько фигур нарисовано, сколько взяли рисунок из кэша, сколько промахнулись, сколько нарисовано сразу, сколько рисунков выпало из кэша);
- тень фигуры рисуется вчетверо меньше и растягивается обратно: размытие тени
  идёт по всей площади фигуры, хотя тень видна только по краям, — тень карточки
  2464×300 пикселей стоила 30 мс; теперь силуэт фигуры ложится на поверхность
  вчетверо меньше, размытие делится на четыре, а готовая картинка растягивается
  обратно билинейно; поверхность тени живёт в окне и растёт вместе с тенью,
  поэтому кадр не создаёт поверхность на каждую тень; тень растягивается только
  туда, где её видно, — в рамку вокруг фигуры: фигура закрывает пиксели под собой,
  а тянуть тень под ней незачем, и растяжение по всей площади фигуры стоило бы
  столько же, сколько экономило размытие; фигура, что пропускает пиксели под
  собой, оставляет тень в полном размере — под прозрачной фигурой тень видна;
  ореол и контур не уменьшаются: тонкий контур в четвертинном размере
  рассыпался бы; фигура меньше 16 пикселей оставляет тень в полном размере — в
  четвертинном размере она потеряла бы форму; углы скруглённой фигуры получают
  свою часть: фигура уходит от угла своего прямоугольника, и тень видна между
  кривой и углом, а обрез этой части лежит внутри фигуры, где фигура его
  закрывает;
- живой ресайз окна: система присылает новый размер окна дважды — размер окна и размер его пикселей, — и оба события красили окно, поэтому шаг ресайза стоил 47 мс; native-слой помнит размер последнего живого ресайза и пропускает событие, что повторяет тот же размер, поэтому окно красится один раз на шаг (27 мс); событие «окно снова видно» (expose) пропустить нельзя — система могла забрать пиксели окна, — поэтому оно красит окно всегда; хост получил метод `SdlSkiaHost.resizeWindow`, который меняет размер окна системы по единицам содержимого;
- слой тем в стиле CSS: тема может держать таблицу стилей — `Theme(css: CssStyleSheet.parse(text))`; правило называет контрол по типу (`button` достаёт и кнопку, и её наследников), по id (`#buyButton` — это `UIElement.styleId`) и по классу (`.danger` — это `UIElement.cssClasses`, `addCssClass` и `removeCssClass` меняют список); правило может назвать состояние (`:hover`, `:pressed`, `:focus`, `:disabled`), и его значение ложится в ветку состояния в `StateValue`; вес правила решает: правило id сильнее правила класса, правило класса сильнее правила типа, а правила одного веса идут в порядке таблицы; значения таблицы стилей ложатся в неявный слой, поэтому значение программы сильнее правила; свойства таблицы стилей — те же, что и у стилей темы: `color`, `background`, `border-color`, `border-width`, `border-radius`, `font-size`, `look`, `padding`, `selection-color` и свои у каждого контрола;
- слой тем в стиле CSS достаёт до окна и до предков: тип `window` называет окно, и правило даёт окну фон страницы; правило может назвать и предков цели — `button.intent-primary label` достаёт метку, что стоит внутри кнопки класса `intent-primary`, поэтому тема красит текст кнопки по её намерению; состояние предка назвать нельзя: значения правил ложатся на контролы один раз, а состояние меняется каждый кадр;
- заливка отмеченного состояния: `CheckBox.boxCheckedFillColor` и `RadioButton.circleCheckedFillColor` красят квадрат и круг отмеченного контрола, а правила CSS дают им цвет (`box-checked-fill-color`, `circle-checked-fill-color`); пустое значение оставляет отмеченный контрол с заливкой покоя;
- тема в стиле Blueprint: `blueprintLightTheme` (`lib/src/blueprint_theme.dart`) — таблица стилей CSS, которая красит набор так, как красит Blueprint 6: светло-серая страница, белые карточки и поля, плоские кнопки с тонкой рамкой и тенью под ними, синий основного намерения для всего, что выбрано или залито; палитра темы — `BlueprintPalette`, токен акцента — `blueprintAccentToken`, а класс контрола называет его намерение (`intent-primary`, `intent-success`, `intent-warning`, `intent-danger`); тёмная тема — `blueprintDarkTheme`, а функция `blueprintTheme(isDark: ...)` выбирает тему по режиму;
- варианты кнопки: `ButtonVariant` (`lib/src/button_variant.dart`) — `solid`, `outline` и `minimal`; кнопка держит вариант в свойстве `variant` и сама вешает класс CSS своего варианта (`variant-outline`, `variant-minimal`), а тема решает, как вариант выглядит, — так же, как она решает вид намерения; solid — это кнопка темы самой, поэтому класса у него нет и правила намерений работают как раньше; правило может назвать пару «намерение + вариант» (`button.intent-primary.variant-outline label` красит текст такой кнопки), а такая пара весит больше обоих правил по отдельности, поэтому порядок правил в таблице на результат не влияет; смена класса переоценивает правила и у потомков, потому что правило может назвать предка;
- смена темы перерисовывает окно целиком: тема красит и фон окна, и вид каждого контрола, а текст меняет цвет вместе с темой. Текст рисуется через SkParagraph, а абзац помнит цвет своего текстового блоба: блоб строится один раз и дальше рисуется тот же, поэтому новый цвет требует нового абзаца, — при смене темы абзац строится заново, а метрики текста не меняются;
- 1005 Dart-тестов, включая file-dialog contract, formatted clipboard snapshots, styles/templates, DataContext inheritance/accessors/reparenting, value precedence/transitions, binding lifecycle/diagnostics, ObservableCollection/ItemsControl/virtualization, ScrollViewer measure/scroll/input/clip, Grid tracks/span/gap/invalidate/HiDPI, DockPanel measure/arrange/invalidate, diagnostics FPS/render-on-demand, synchronous live-resize frame с увеличением physical backbuffer, layout constraints/alignment, infinite text width, clipping/rendering, horizontal scrolling, mouse caret/selection, pointer capture, surrogate pairs, composition, clipboard, recursive dispose, semantics tree, packaging, native ScrollViewer automation, render-on-demand, scheduler counters и направление раскладки (21 тест), многострочный ввод: перенос по словам, вертикальная прокрутка, Shift+Enter и навигация по строкам (15 тестов), флажок: два состояния, связь с моделью, клавиатура, рисование галочки и семантика (16 тестов), группа radio: взаимное исключение кнопок, выбор в свойстве группы, связь с моделью, стрелки, focus scope, вложенные группы и семантика (18 тестов), focus ring вокруг метки флажка и
radio-кнопки: зазор, форма кольца и видимость самого знака (2 теста),
переключатель с анимацией: состояния, связь с моделью, клавиатура,
скольжение бегунка, рисование и семантика (23 теста), ползунок: диапазон,
шаг, drag бегунка, клавиатура, рисование и семантика (24 теста),
индикатор работы: доля сделанного, едущий сегмент, связь с моделью,
рисование и семантика (15 тестов), разделитель: линия в обе
направления, толщина, цвет и семантика (8 тестов), пустое место:
остаток панели, делёж остатка между разделителями и пустая
отрисовка (8 тестов), картинка и иконка: размер, масштаб, режимы
вписывания, декодирование, освобождение картинки и чтение файла
(22 теста), векторная картинка: разметка, фигуры, контуры, группы,
трансформации, цвета, `viewBox`, `use` и отрисовка (21 тест), темирование: значение, зависящее от состояния, токены и наследование тем, неявные стили и их приоритет (28 тестов), темирование второго шага: цвет текста под состоянием, круг и точка radio-кнопки, дорожка и бегунок ползунка (15 тестов), темирование третьего шага: заливка рамки, линия разделителя, дорожка и заполненная часть индикатора, дорожка и бегунок полосы прокрутки (8 тестов), темирование четвёртого шага: текст, фон, выделение, каретка и набор IME поля ввода (11 тестов), темирование пятого шага: фон окна (8 тестов), готовые темы Aqua: цвета всех контролов в обеих темах (30 тестов), свойства формы: радиус и обводка кнопок и полей (13 тестов), форма рамки и флажка (7 тестов), темы Jaguar: палитра обоих наборов, ореол фокуса и кнопка по умолчанию (49 тестов), повреждённая область окна: первый кадр рисует всё окно, изменённый контрол — свою область, а контрол вне области не рисуется (8 тестов), жесты GTK: щелчок, перетаскивание, свайп и соревнование жестов в группе (10 тестов).

- сплит-views по образцу libadwaita: `NavigationSplitView` (`lib/src/navigation_split_view.dart`) — окно с сайдбаром и содержимым, `OverlaySplitView` (`lib/src/overlay_split_view.dart`) — содержимое с панелью поверх него. Общая механика живёт во внутреннем `SplitViewBase` (`lib/src/split_view_base.dart`): две части, общая граница между ними, тень плавающей панели, анимация появления и ухода, хуки `isFloatingAt`, `hidesPanelWhenFloating` и `firstPaneHasTheWidth`. Границу рисует `SplitHandle` (`lib/src/split_handle.dart`) — тонкая линия с полосой захвата в 8 пикселей, которую тянут через `DragController`; ширина панели меняется с учётом минимальной и максимальной ширины и знака направления раскладки. Панели, которой не хватает места, налезает на соседа и стоит над ним с тенью; окно уже контрольной точки (`breakpoint`, 400 пикселей) сворачивает сайдбар, и `showSidebar()`/`hideSidebar()` увозят и привозят его с анимацией в 200 мс. Тема красит оба вида через CSS: `background`, `handle-color`, `shadow-color` и `shadow-blur`;

- брейкпойнты по образцу libadwaita: `BreakpointView`
  (`lib/src/breakpoint_view.dart`) — вид, что держит содержимое окна и меняет
  состояние других виджетов, когда окно пересекает контрольную точку. Условие
  (`BreakpointCondition` в `lib/src/breakpoint.dart`) — предел ширины или
  высоты окна: условие по ширине выполнено, пока ширина не больше значения.
  Набор сеттеров (`BreakpointSetter`) пишет значения в свойства других
  виджетов, пока условие выполнено, а когда условие перестало выполняться,
  свойства получают прежние значения обратно. Значение сеттера должно иметь
  тип свойства: целое число подходит свойству дробного числа (`300` → `300.0`),
  а слово в свойство дробного числа не подходит и сеттер отвергается. Вид
  смотрит на размер окна, поэтому окно рассказало о своей смене размера:
  `WindowHost` получил `logicalSize` и `addSizeChangedListener`, а `Window`
  зовёт слушателей до нового измерения дерева — значение свойства меняется в
  том же кадре;

- щелчок мимо плавающей панели убирает её: `SplitViewBase` ловит пресс
  указателя в фазе `capture`, раньше цели события, и пресс вне панели убирает
  панель, не доходя до содержимого под ней, — как в popup-слое. Части
  сплит-view стали его детьми: раньше конструктор клал их в поля напрямую, и
  у них не было логического родителя, — событие части шло мимо сплит-view;
- команды и горячие клавиши: `Command` (`lib/src/command.dart`) — действие
  программы в одном месте: `canExecute` говорит, может ли действие идти сейчас, а
  `execute` выполняет его. Кнопка, пункт меню и горячая клавиша работают с
  командой одинаково: выполняют её, когда она может идти, и молчат, когда не
  может. Контрол команды, которая не может идти, выключен, и оживает, когда
  программа говорит команде об изменении (`notifyChanged()`). `Hotkey`
  (`lib/src/hotkey.dart`) — сочетание клавиш: ключ и модификаторы, главный из
  которых — Ctrl на Windows и Linux и Command на Mac OS X, поэтому горячая
  клавиша `Ctrl+S` работает везде. `HotkeyRegistry` — реестр сочетаний окна:
  у одного сочетания одна команда, а при повторной привязке остаётся последняя,
  и привязка говорит, какую команду она заменила. Пункт меню показывает
  горячую клавишу, что на самом деле запускает его команду. Клавиши клавиатуры
  получили свои имена: буквы и цифры сохраняют свои, а именованные клавиши SDL
  получают свои, — иначе горячая клавиша `Ctrl+S` искала бы клавишу по номеру;
- меню программы: `MenuBar` (`lib/src/menu_bar.dart`) — полоса заголовков меню.
  Заголовок (`MenuBarItem`) держит своё меню и открывает его под собой в popup-слое
  окна. Открытое меню одно: нажатие на другой заголовок открывает его и закрывает
  прежнее, а нажатие на тот же заголовок закрывает меню. У заголовка может быть
  своя горячая клавиша (`Alt+F` открывает меню «Файл»), и она живёт в реестре
  сочетаний окна, пока заголовок в окне. Команды пунктов живут в реестре сочетаний
  программы (`Application.hotkeys`), поэтому горячая клавиша работает в каждом
  окне программы, а пункт меню показывает горячую клавишу, что на самом деле
  запускает его команду;
- форма указателя: `Cursor` (`lib/src/cursor.dart`) — формы, которые знает
  система: стрелка, I-beam поля текста, рука над ссылкой, стрелки изменения
  размера в обе стороны и по диагонали, перенос, часы, крест и запрет. Форма —
  наследуемое свойство `UIElement.cursor`, как обрезка текста: значение
  родителя достаётся его детям, поэтому I-beam поля текста доходит до частей
  поля, а рука ссылки — до текста ссылки. Окно следит за элементом под
  указателем и говорит хосту форму, которую надо показать, а само знает
  текущую форму (`window.cursor`). Поле текста, ссылка и граница сплит-view
  держат свои формы: I-beam, рука и стрелки ширины. Native-часть выросла до
  ABI 13: курсоры системы делаются один раз и хранятся в окне. События
  указателя несут состояние клавиш `Shift`, `Ctrl`, `Alt` и `Meta`, поэтому
  программа отличает клик с ними от обычного; native-часть выросла до ABI 14
  ради этого, и структура события не менялась — поле состояния клавиш было
  и раньше, его просто не заполняли для мыши;
- стек отмены: `UndoStack` (`lib/src/undo_stack.dart`) — стек изменений, которые
  можно отменить. Запись (`UndoRecord`) знает, как отменить своё изменение и как
  его вернуть, а две соседние записи могут слиться в одну, поэтому серия
  изменений одного вида становится одним шагом отмены. Стек говорит о своих
  изменениях, поэтому программа может показать состояние отмены в меню или в
  кнопке, а новая правка выбрасывает те изменения, что можно было повторить.
  Текстовый буфер (`lib/src/text_buffer.dart`) держит такой стек у себя, и запись
  текста (`TextUndoRecord`) знает диапазон текста, старый и новый текст и
  выделение до и после правки, — отмена возвращает и текст, и каретку. Поле
  текста и поле многострочного текста отменяют правку по Ctrl+Z и возвращают её
  по Ctrl+Shift+Z, а буквы подряд и удаления клавишей Backspace — это один шаг
  отмены; текст вставки или вырезания — шаг отдельный;
- тема иконок: `IconTheme` (`lib/src/icon_theme.dart`) — тема именованных иконок:
  имя ведёт к картинке, вес — к начертанию, а тема говорит о своих изменениях,
  чтобы окно перерисовывало иконки. У окна своя тема, у программы своя, и окно
  смотрит сначала на свою, — как с реестрами горячих клавиш. `IconData` держит
  разметку иконки в нескольких начертаниях, `IconWeight` их называет: thin,
  light, regular, bold, fill и duotone. `Icon` — иконка темы: она называет
  иконку (`iconName`), берёт её картинку из темы окна, стоит в квадрате
  заданного размера и берёт цвет контрола, который её держит, — поэтому тема
  красит иконки так же, как текст. Разборщик SVG учитывает атрибуты корня
  картинки и принимает цвет `currentColor`, так что одна и та же разметка даёт
  картинку любого цвета;
- набор иконок Phosphor (MIT) вложен в пакет: `lib/src/icons/phosphor.dart`
  (1512 иконок в начертании regular) и публичная библиотека
  `package:duix/icons.dart`. Набор живёт отдельно от ядра, поэтому программа
  без иконок его не таскает. Скрипт `tool/generate_icons.py` собирает файл
  Dart из SVG-файлов набора, а лицензия MIT лежит в `third_party/phosphor-icons`;
- иконка в кнопке: свойство `icon` кнопки — имя иконки в теме, `iconSize` и
  `iconColor` — размер и цвет. Кнопка показывает иконку вместо текста и рисует
  её по центру, а текст программы ждёт, пока иконка не уйдёт, — как в GTK4,
  где `icon-name` заменяет ребёнка кнопки. Кнопка с иконкой и текстом — это
  программа сама: иконка и текст стоят в боксе;
- тема красит иконки: таблица стилей знает тип `icon`, поэтому правило красит
  иконку так же, как текст программы, а правило с предком красит иконку кнопки
  по намерению этой кнопки (`button.intent-primary icon`). Темы Blueprint
  (светлая и тёмная) и Aqua красят свои иконки, поэтому в тёмной теме иконки
  светлые. Цвет иконки кнопки пуст по умолчанию: тогда иконка берёт цвет темы,
  а цвет, который поставила программа, сильнее цвета темы;
- вкладки с заголовками: `TabControl` (`lib/src/tab_control.dart`) и `Tab` —
  страницы тетради под своими заголовками, как в GTK4 и как в BlueprintJS.
  Страница держит содержимое и данные своего заголовка (заголовок и иконку),
  а контрол рисует заголовки сам и показывает содержимое выбранной страницы.
  Клик по заголовку выбирает страницу, стрелки и `Page Up`/`Page Down` ходят
  по страницам, а место заголовков задаёт свойство `tabPosition` (`top`,
  `bottom`, `left`, `right`) — у GTK4 и у Blueprint заголовки сверху. Тема
  красит заголовки через свойства контрола (`labelColor`,
  `selectedLabelColor`, `underlineColor`, `dividerColor`) и через тип
  `tab-control` в таблице стилей;
- таблица: `DataGrid` (`lib/src/data_grid.dart`) и `DataGridColumn` — таблица как список с несколькими колонками, как `GtkColumnView` в GTK4 и как таблица в BlueprintJS. Колонки задаёт программа: заголовок, ширина, значение ячейки и, если колонку можно сортировать, ключ сортировки или свой компаратор. Клик по заголовку колонки ставит строки в её порядок, следующий клик переворачивает порядок, а метка справа от заголовка показывает сторону сортировки. Сортировка не меняет выбор: выбранные строки остаются выбранными, потому что сортировка — это только порядок строк. Клик по строке выбирает её, стрелки и `Home`/`End` ходят по строкам, `Space` и `Enter` выбирают выбранную строку, а кольцо фокуса стоит вокруг неё. Строки приходят из той же цепочки моделей, что и у списка: модель, модель фильтра и модель выделения. Строки листаются внутри своей области: полоса заголовков стоит на месте, колесо мыши листает строки, справа у строк стоит полоса прокрутки, пока строки не помещаются, а `Page Up` и `Page Down` ходят по выбору на страницу. Колонки листаются вбок: колонка, что шире места, уходит под следующую, колесо мыши листает колонки, под строками стоит полоса прокрутки, пока колонки не помещаются, а заголовки колонок листаются вместе с ячейками. В ячейке может стоять свой виджет: колонка задаёт построитель ячейки, а таблица строит виджет только для строк, что стоят в видимой части таблицы, и отпускает его, когда строка уходит. Правый клик по строке выбирает строку и открывает меню строки в точке указателя: меню задаёт программа построителем, а таблица без построителя правый клик игнорирует. Модель выделения таблицы держит много строк: `Shift` со стрелками расширяет выбор, `Ctrl+A` выбирает все строки, а обычный клик выбирает одну строку и отнимает выбор у остальных. Мышь выбирает много строк тоже: `Ctrl` с кликом добавляет строку к выбору или отнимает её, а `Shift` с кликом расширяет выбор от последней выбранной строки. Нечётные строки могут брать полосу: цветом `alternatingRowColor`, что по умолчанию пуст. Ширину колонки меняет пользователь, перетаскивая разделитель между колонками в полосе заголовков, а программа задаёт её сама через `setColumnWidth`. Кольцо фокуса стоит вокруг выбранной строки и обрезается телом таблицы, поэтому строка, ушедшая за её пределы, кольца не имеет. Листание не меняет порядок строк и не отнимает выбор: выбранная строка остаётся выбранной и остаётся в видимой части таблицы. Тема красит таблицу через свойства контрола (`labelColor`, `headerLabelColor`, `selectionColor`, `hoverColor`, `dividerColor`, `sortIndicatorColor`) и через тип `data-grid` в таблице стилей;
- текст без комнаты: `TextRendering.textLayout()` и `namedTextLayout()` не спрашивают
  backend о раскладке, когда ширина не положительна или не число, — возвращается
  `EmptyTextLayout` (`lib/src/text_layout.dart`) с нулевым размером, и текст не рисуется.
  Правило общее для набора: контрол без комнаты меряется в ноль и не ломает окно.
  Редактор текста (`lib/src/text_editor.dart`) не спрашивает backend о раскладке, когда
  комнаты нет, а нативный factory (`lib/src/native/native_text_layout.dart`) отдаёт
  пустую раскладку вместо отказа.
  Нативный backend не умеет строить раскладку без ширины, и окно падало на живом
  ресайзе, когда панель сплит-view сжималась до нуля;
- шапка окна: `HeaderBar` (`lib/src/header_bar.dart`) по образцу
  `Adw.HeaderBar` — три слота (`start`, `center`, `end`) и истинное
  центрирование центрального слота по центру окна, а не по центру свободного
  места между слотами; при нехватке места центральный виджет берёт жёсткую
  ширину и режет текст. Шапка рисует кнопки окна сама: на macOS три круглых
  «светофора» слева, на остальных системах три плоские кнопки справа; сторона
  следует за системой (`window.platform`, `PlatformFamily`) и задаётся
  `controlsPlacement`. Пустое место шапки становится drag-регионом окна
  (`window.dragRegions`), а окно без системной рамки (`hasSystemFrame = false`)
  получает свою границу ресайза (`resizeBorder`) — нативный слой отдаёт
  системе `SDL_SetWindowHitTest` с `SDL_HITTEST_DRAGGABLE` и восемью зонами
  ресайза. Минимация, разворачивание и восстановление окна и семейство системы
  пришли из native-слоя (ABI 29);
- рамка окна: окно без системной рамки скругляет углы (`cornerRadius`) и рисует
  волосяную линию вокруг себя (`borderColor`, `borderWidth`) поверх всего, что
  показывает, поэтому заливка кнопки × повторяет скругление угла. Обрезка идёт
  через `DrawingContext.pushClipRRect` (Skia `clipRRect`, ABI 30). Углы окна
  режет не регион окна, а альфа-канал буфера кадров: окно без системной рамки
  создаётся с `SDL_WINDOW_TRANSPARENT` (ABI 31), кадр очищается в
  `rgba(0,0,0,0)`, а фон рисуется как сглаженный скруглённый прямоугольник,
  поэтому край угла плавный, а не лестница. Развёрнутое окно и окно с
  системной рамкой скруглений не имеют;

### 3.2. Проверенное поведение

- Нативный пример запускается.
- Заголовок и кнопка видимы.
- Нажатие кнопки обновляет существующий `Label`.
- Идентичность `Label` сохраняется.
- Белый фон окна отображается корректно.
- HiDPI-масштабирование подтверждено на 4K-дисплее.
- `dart analyze` проходит без замечаний.
- Полный `dart test` проходит: все 987 тестов, включая 6 file-dialog contract-тестов, 4 style-теста, 3 control-template-теста, 6 DataContext-тестов, 9 value-precedence-тестов, 13 binding-тестов, 17 ItemsControl/virtualization-тестов, 11 ScrollViewer-тестов, 18 Grid-тестов, 7 DockPanel-тестов, 5 TextBox measurement-тестов, 2 native text-drawing-теста, 12 recursive dispose-тестов, 11 semantics-тестов, native ScrollViewer automation и все clipboard-сценарии.
- Packaging на Windows x64 проверен end-to-end: `cmake --install` кладёт `dui_native.dll` (8 347 648 байт) и `icudtl.dat` (10 468 208 байт) в один каталог install-дерева; DLL тянет только системные Windows DLL (ole32, KERNEL32, USER32, SHELL32, WINMM, ADVAPI32, SETUPAPI, GDI32, OLEAUT32, IMM32, VERSION), private-зависимостей нет.
- Бандл воспроизводим: два подряд прогона `python tools/package.py` дали одинаковый sha256 архива `7553dc6e1a9a450f25cc9ea8a8609d69543d6a1172e087e5f06fdc6f18f6deec`.
- Сквозная проверка бандла проходит: программа, запущенная из другого рабочего каталога, находит библиотеку рядом с exe и шейпит Unicode-текст — «dui_native ABI 2 loaded from the bundle, shaped width 93.4». Негативный контроль: без `icudtl.dat` рядом с библиотекой раскладка не создаётся (`SkParagraph creation failed`), то есть проверка не пустая.
- Классификация зависимостей проверена синтетическими случаями: на Linux private — только библиотеки из дерева сборки проекта (GTK и libstdc++ считаются системными), на macOS private — `@rpath`-зависимости, на Windows — DLL, которых нет в System32.
- Install-правила покрыты тестом с тегом `native`: он запускает `cmake --install` во временный каталог и требует, чтобы библиотека и ICU-файл лежали в одном каталоге.
- ScrollViewer автоматизирован на реальном native backend: drag вертикального ползунка на всю свободную длину трека прокручивает до конца (offset 540 при extent 740 и viewport 200), перетаскивание дальше границ клампится в 0 и в максимум, ползунок следует за offset, клик по треку прокручивает на один viewport, клавиши `down`/`pageup`/`end`/`home` дают 240/40/540/0. Проверено и в native-тесте, и в smoke примера.
- Найдена и устранена опасность параллельных native-тестов: SDL video не потокобезопасен, и два файла с native-окнами в параллельных изолятах (`dart test` запускает файлы параллельно) роняли процесс с `STATUS_STACK_BUFFER_OVERRUN`. Воспроизведено и на двух копиях одного и того же pre-existing файла, то есть проблема не в новом тесте. `dart_test.yaml` теперь задаёт `concurrency: 1`; native-прогон стабильно проходит 36/36 при повторных запусках.
- Потокобезопасность native-слоя закрыта: все SDL-вызовы сериализованы process-wide рекурсивным мьютексом, второй host в процессе отклоняется с явным сообщением, `SDL_Quit()` больше не вызывается. Параллельный прогон native-файлов (`--concurrency=4`) больше не роняет процесс: вместо аварии тесты получают ошибку «Only one native host per process is supported». Три новых теста в `test/native_thread_safety_test.dart` доказывают это изолированно: два изолята одновременно тянут host (один выигрывает, второй получает понятную ошибку, процесс жив), host снова доступен после освобождения, два изолята одновременно шейпят текст.
- Quick start проверен end-to-end на «чужом» приложении с зависимостью на собранную папку дистрибуции: `dart run` находит библиотеку внутри пакета (`Library loaded from: …\publish\native\bin\windows-x64\dui_native.dll`) и рисует окно; `dart compile exe` + `dart run duix:setup_native .` дают собранное приложение, которое грузит библиотеку рядом с exe. Установлено ограничение: в AOT package-конфигурация недоступна (`Isolate.resolvePackageUri` возвращает null), поэтому рядом с exe библиотеку копирует `setup_native`.
- Дерево семантики подтверждено тестами: роли и имена зеркалят дерево UI, элементы без роли сворачиваются, фокус и выделение отражаются в снимке, состояние disabled и границы совпадают с контролом, контрол забирает имя label-контента, `ItemsControl` даёт list с элементами, а disposed-контрол в дерево не попадает.
- Мост Windows UI Automation подтверждён на живой системе: UIA-клиент читает дерево окна (`Window "DUI accessibility"` → `Custom` → `Text`, `Button`, `Edit`), у элементов верные имя, тип управления, границы на экране и состояния (`IsEnabled`, `IsControlElement`, `IsContentElement` — TRUE), фокус отмечен у кнопки, `FrameworkId` — `Dui`.
- Шаблоны есть у всего набора виджетов, который рисует свой вид: `Label`, `Border`, `ScrollBar` и `Button`. Шаблон `Label` заменяет её текст, шаблон `Border` показывает содержимое через `ContentPresenter`, шаблон `ScrollBar` рисует полосу и бегунок. Снимок экрана примера `native_aqua_button` подтвердил бейдж с шаблоном и карточку с шаблоном.
- Части шаблона проверены тестами и снимком экрана: шаблон `TextBox` размещает часть с текстом и текст остаётся на месте, текст не пропадает и когда шаблон часть не разместил, часть переживает замену шаблона и освобождается вместе с контролом; шаблон `ScrollViewer` размещает содержимое и обе полосы, содержимое обрезается по месту части, полосы следуют за смещением вьюпорта.
- Темирование второго шага проверено тестами и снимком экрана: тема красит текст метки, круг и точку radio-кнопки, дорожку, заполненную часть и бегунок ползунка; состояние контрола выбирает свой цвет, а запрещённый контрол берёт цвет запрещённого состояния.
- Темирование третьего шага проверено тестами и снимком экрана: тема красит заливку рамки, линию разделителя, дорожку и заполненную часть индикатора работы, дорожку и бегунок полосы прокрутки; полосы прокрутки внутри прокручиваемой области и многострочного поля берут цвета темы вместе с остальной программой.
- Стиль проверяет тип значения: значение не того типа, что ждёт свойство, даёт понятную ошибку «Setter for color cannot take a value of type Color», а не падение внутри системы свойств.
- Темирование четвёртого шага проверено тестами и снимком экрана: тема красит текст и фон поля ввода, выделение, каретку и набор IME; цвет текста поля следует за состоянием контрола, а стиль одного поля не достаёт до другого.
- Темирование пятого шага проверено тестами и снимком экрана: тема красит фон окна, цвет программы сильнее стиля темы, тема без стиля окна снимает прежний фон, а тема приложения красит окно без темы своего собственного.
- Форма рамки и флажка проверена тестами и снимком экрана: рамка рисуется скруглённой и с обводкой, флажок — скруглённым квадратом, и темы Aqua дают им форму своего стиля.
- Свойства формы проверены тестами и снимками экрана: кнопка и поля рисуются скруглёнными и с обводкой, когда тема задаёт радиус и толщину рамки, а без радиуса остаются прямыми; темы Aqua дают кнопке и полям скругление и тонкую рамку.
- Готовые темы Aqua проверены тестами и снимками экрана: обе темы красят каждый контрол набора своими цветами, обе красят один и тот же набор свойств, тема красит кольцо фокуса, а токен акцента отдаёт акцентный цвет темы. Пример `example/native_aqua_theme.dart` переключает тему по щелчку и проверяет, что новая тема дошла до окна, кнопки, флажка и поля.
- Темы Jaguar проверены тестами и снимком экрана: обе темы красят каждый контрол набора палитрой Jaguar, обе красят один и тот же набор свойств, ореол фокуса вокруг контрола несёт акцентный цвет темы, кнопка по умолчанию красит своим цветом и пульсирует, а radio-кнопка заливает круг. Пример `example/native_aqua_theme.dart` переключает тему по щелчку и проверяет, что новая тема дошла до окна, кнопки, флажка, поля и полосы прокрутки.
- Ссылка проверена тестами и снимком экрана: клик и клавиши Space и Enter активируют её, под указателем она берёт фокус и цвет своего состояния, подчёркивание стоит под базовой линией текста, а запрещённая ссылка серая и не активируется.
- Список проверен тестами и снимком экрана: список показывает предметы
  модели и видимые предметы модели фильтра, щелчок выбирает предмет под
  указателем, стрелки и клавиши Home и End ходят по предметам, Space
  активирует выбранный предмет, выделение едет вместе с предметами
  модели, выбранные предметы отмечаются цветом темы, а список в рамке
  рисует свою рамку и держит предметы внутри неё.
- Поле со списком проверено тестами и снимком экрана: поле показывает
  выбранный предмет и заполнитель, щелчок открывает список предметов в
  popup-слое, щелчок по предмету выбирает его и закрывает список, Escape
  возвращает выбор к прежнему, стрелки двигают выбор, а модель фильтра
  прячет предметы и в списке поля.
- Меню проверено тестами и снимком экрана: меню показывает тексты пунктов и
  тексты горячих клавиш, щелчок выбирает пункт под указателем, стрелки и
  клавиши Home и End ходят по пунктам и перескакивают разделители и
  недоступные пункты, Enter выбирает пункт, который стоит под указателем,
  пункт с состоянием меняет его, а всплывающее меню открывается в
  popup-слое и закрывается по Escape, по щелчку в сторону и после выбора
  пункта.
- Дерево проверено тестами и снимком экрана: дерево показывает корни и
  прячет детей, маркер открывает узел и закрывает его, выбор остаётся на
  своём узле, когда дерево открывается, стрелки ходят по видимым узлам,
  правая стрелка открывает узел, левая закрывает его или переходит к
  родителю, пробел открывает и закрывает узел, Enter выбирает узел, а щелчок
  по маркеру открывает узел, а щелчок по строке выбирает его.
- Сигналы проверены тестами: список и дерево стоят на общем контракте,
  щелчок говорит о предмете, двойной щелчок выбирает его и говорит
  отдельно, пара щелчков выбирает предмет один раз, `activateOnSingleClick`
  переносит выбор на одиночный щелчок, щелчок по маркеру узла не выбирает
  узел, а дерево говорит о раскрытии и закрытии узла. Модель предметов
  говорит о приходе и уходе предмета, а модель фильтра — о том, какие
  предметы стали видны.
- Контейнер с заголовком проверен тестами и снимком экрана: рамка
  разрывается под заголовком и остаётся замкнутой без него, заголовок
  стоит на верхнем краю рамки, содержимое лежит внутри рамки, а тема
  красит заголовок и рамку и даёт рамке скруглённые углы.
- Темирование проверено тестами и снимком экрана: стиль темы достаётся до кнопки, флажка и переключателя через неявный слой; тема окна перекрывает тему приложения, а тема элемента — тему его родителя; смена темы пересобирает значения и снимает стиль, которого в новой теме нет; собственный стиль контрола и заданное программой значение остаются важнее стиля темы; токен темы один и тот же в программе и в пакете темы, потому что это одна и та же константа.
- Направление абзаца проверено на native backend: в right-to-left абзаце
  первый прогон строки стоит справа, каретка первого символа иврита — на
  правом крае текста, клик по правому краю поля ставит каретку в начало
  строки, а в left-to-right поле тот же клик по левому краю попадает в
  последний символ — иврит внутри прогона всегда читается справа налево.
- Направление раскладки подтверждено и снимком экрана примера `example/native_flow_direction.dart`: заголовок и текст поля стоят у правого края, первый ребёнок горизонтальной панели — справа, вертикальная полоса вьюпорта — слева, горизонтальная полоса начинается у правого края.
- Направление раскладки проверено тестами: направление наследуется по дереву, собственное значение элемента важнее наследованного, направление окна достаётся содержимому, логическое выравнивание `start`/`end` разрешается по направлению, горизонтальная панель и док зеркалятся, текст поля в right-to-left начинается у правого края поля и клик попадает в текст, горизонтальная полоса прокрутки начинается у правого края, вертикальная полоса вьюпорта стоит слева, а содержимое вьюпорта начинается у правого края.
- Исправлен перенос строки на самой границе бокса: текст, ширина которого совпадает с шириной бокса, больше не переносит последнее слово на следующую строку (допуск в один физический пиксель в раскладке Skia). Раньше кнопка показывала «Продолжит», а бейдж — «Badg».
- Графика слоя подтверждена и тестами, и снимком экрана: окно примера `example/native_graphics.dart` рисует кубическую кривую (`drawPath`), белую карточку с мягкой тенью и два прямоугольника, где жёлтый и бирюзовый накладываются в оливковый (`BlendMode.multiply`) с прозрачностью 0.8.
- Recursive dispose подтверждён тестами: поддерево освобождает native-раскладки, disposed-элемент отсоединяется от родителя (список детей пустеет), все потомки получают `isDisposed`, повторный dispose не освобождает ресурсы дважды, фокус снимается, disposed-элемент нельзя вернуть в дерево, `Window.dispose()` освобождает контент, а `close()` оставляет его жить.
- CI-команды проверены локально: `dart format --output=none --set-exit-if-changed lib example test` возвращает 0, `dart analyze` чист, `dart test --exclude-tags clipboard,native` проходит 226 тестов, `dart test --tags native --exclude-tags clipboard` проходит 36 native-тестов. YAML workflow разобран и проверен по структуре; с 2026-11-27 он ещё и отработал на GitHub — job `Dart` зелёный на всех трёх ОС.
- Legacy text drawing подтверждён native-тестом: ширина, возвращённая `dui_draw_text`, совпадает с шириной раскладки `dui_text_layout_create` для того же текста, шрифта и scale; ASCII, кириллица, emoji и RTL-строка рисуются во всех трёх выравниваниях.
- Idle CPU после перевода `drawText` на SkParagraph не вырос: кэш раскладки на окне вернул 1.54% (до кэша было 3.08%), при этом текст теперь shaped.
- `TextBox` измеряется теми же метриками раскладки, что и `Label`: desired width = ширина `Label` + 16, desired height = высота `Label` + 8. Текстовая часть масштабируется с `fontSize` (удвоение `fontSize` удваивает ширину текста), padding остаётся постоянным. Узкий available width клампится вместо падения, изменение текста и remount переизмеряют контрол.
- Native backend подтверждает ту же формулу на реальных SkParagraph-метриках: `TextBox` и `Label` с одинаковым текстом и `fontSize` дают `TextBox.width == Label.width + 16`, а смена текста увеличивает измерение.
- Native library с `IFileOpenDialog` пересобрана, Paragraph smoke проходит. Headless-тесты подтверждают standalone dialog с parent и без него, передачу title/initialDirectory/filters, selected path и `null` при отмене или без backend; пользователь подтвердил parent/ownerless-варианты, фильтры и начальный каталог Windows-примера.
- В formatted clipboard тесте проходят round-trip и восстановление прежнего значения для Unicode plain text, Windows `text/html`/CF_HTML, `application/xhtml+xml`, binary с нулевыми байтами и empty payload. Четыре native clipboard-сценария дополнительно прошли три повторных запуска. CF_HTML формируется с UTF-8 byte offsets, а чтение возвращает fragment без служебного header; остальные MIME-форматы сохраняются. Ручная вставка в сторонние приложения ещё не проверялась.
- Clipboard snapshot/restore покрывает весь набор, перечисляемый MIME API: plain text, CF_HTML, XHTML, binary и empty payload. `clearClipboard()` восстанавливает исходно пустое состояние. Произвольные native-only clipboard formats, не представленные SDL/CF_HTML MIME API, в snapshot не входят.
- Публичный `Window` clipboard API проверен отдельно на headless handler и реальном `SdlSkiaHost`: приложение использует MIME strings и Dart byte lists без FFI/native types. Отсутствие backend возвращает `false`/`null`; native HTML round-trip проходит через тот же `WindowHost` contract.
- Style setters применяются и удаляются через style layer, local/binding маскируют их по общим правилам, несовместимый target type отклоняется. Template factory Button вызывается один раз; content replacement, text и pressed updates сохраняют visual identity. Custom render заменяет default background, keyboard/pointer activation и focus ring продолжают работать.
- Native Aqua smoke на Windows проверяет hover enter/leave, pressed/release, pointer click, Space и сохранение template identity; Skia-вызов rounded rect проходит в native ABI-тесте, а smoke завершается после 3 кадров: scale 2.0, logical 520×320, physical 1040×640. Обновлённый визуальный результат ещё не подтверждён пользователем.
- DataContext рекурсивно наследуется, публикует notifications descendants, восстанавливает актуальное inherited value после очистки local и меняется при detach/reparent. Item context в ItemsControl остаётся local и передаётся вложенным контролам. Typed accessors возвращают совпадение или null, а required accessor выбрасывает понятный `StateError` для absent/wrong type.
- Полная цепочка value layers подтверждена тестами: masked source updates не создают ложных notifications, снятие верхнего слоя восстанавливает effective value, замена binding поверх local публикует корректное previous value. Two-way setter продолжает писать в источник под animation mask; nullable layers различаются по наличию записи, а не по `null`.
- Native items smoke на Windows проходит прокрутку к середине и концу списка из 100 000 строк: после завершения создано 16 контейнеров, extent=2 400 000, отрисованы 3 кадра. Строки примера имеют фиксированную высоту 24; переменная высота проверяется headless-тестом. Ручная проверка примера подтверждена пользователем.
- Cancel/dispose bindings не изменяют последнее effective value, source после отмены не влияет на контрол. Повторная запись того же two-way value и synchronous reentrant notification не создают дополнительных property changes; failed initial read оставляет прежний binding активным.
- Native integration-тест подтверждает, что Dart callback выполняет `beginFrame/present` до возврата из `SDL_SetWindowSize`, получает logical size 240×120 и увеличенный physical backbuffer. Непрерывный drag и maximize двойным щелчком по рамке подтверждены пользователем.
- Margin включается в `desiredSize` и исключается из фактических `bounds`; start/center/end/stretch выравнивание проверено по координатам, а `arrangedSize` сохраняет размер исходного слота.
- Повторный `presentWindow()` без invalidate не увеличивает render/present counters; изменение `Label.text` планирует ровно один следующий кадр. SDL expose/resize могут законно запланировать дополнительный кадр.
- Несколько invalidate до кадра увеличивают `scheduled` и вызывают wake-up только один раз; `layout` и `painted` увеличиваются на каждом обработанном кадре, а пустой `renderFrame()` ничего не рисует.
- Native integration-тест подтверждает `Timer → Label.text → invalidate`: от стабильного baseline добавляется ровно один scheduled/layout/painted/presented.
- Рекурсивный `Window.updateLayout()` во время measure выбрасывает `StateError`, сбрасывает guard через `finally` и не мешает следующему нормальному кадру.
- Два последовательных benchmark-запуска на Windows дали idle process CPU 1.54% и 1.53% за примерно 1 с, без новых кадров после стартовых `scheduled/layout/painted/presented=2/2/2/2`.
- Каждый запуск выполнил 60 async updates ровно за 60 кадров; итоговые counters 62/62/62/62. Медианная invalidate→present latency 16.49 и 16.28 мс, максимум 16.98 и 17.10 мс; средняя latency зависит от фазы таймера и составила 15.48 и 12.05 мс.
- На Windows подтверждены реальные SDL Start/Stop/SetTextInputArea и активное состояние ввода при focus; потеря focus и close останавливают ввод.
- Input area и caret преобразуются из logical UI units в SDL window units; caret вычисляется через `TextLayout`.
- `TextBox` при text input заменяет активное selection, сохраняет направление anchor/extent и обновляет source двустороннего binding.
- Backspace/Delete удаляют выделение или целую surrogate pair; внешнее сокращение текста ограничивает offsets новой длиной.
- Routed Left/Right, Home/End, Shift selection, Ctrl/Cmd word navigation, Select All и Cut/Copy/Paste проходят через `Window.dispatchKeyDown()`; направление selection и two-way binding проверены.
- Left на offset 0 и Right на `text.length` сохраняют caret на границе вместо генерации `-1`/`length + 1`; отдельная регрессия покрывает обычную и word-навигацию, Shift selection и surrogate pair `A😀B`.
- Primary click устанавливает caret через `TextLayout`; drag сохраняет anchor, работает в обоих направлениях и за границами контрола благодаря pointer capture. Клик не оставляет caret внутри surrogate pair и не изменяет binding source.
- `TextBox` использует unbounded single-line layout и автоматический horizontal scroll offset: End и drag за правой границей показывают конец, Home возвращает начало, Left/Right удерживают caret в видимой области. Mouse hit-test и SDL caret получают то же смещение, selection/composition рисуются вместе с прокрученным текстом.
- Текст, selection, composition и caret заключены в Skia clip content bounds; обычный selection рисуется до текста, caret — после него. Focus/collapsed/IME-состояния проверены render-командами.
- Исправлена native-геометрия: `getRectsForRange()` получает UTF-16 offsets без преобразования в UTF-8 bytes, а caret строится по `getGlyphInfoAtUTF16Offset()` или последнему text box для конца строки с учётом направления текста.
- Регрессионный тест на `A😀B` при scale 2.0 проверяет строго возрастающие caret coordinates на offsets 0/1/3/4 и соответствие selection rects диапазонам `0..1`, `1..3` и всего текста. До исправления тест воспроизводил caret `x = 0` после `A`.
- SDL clipboard на Windows выполняет Unicode round-trip, освобождает native string через C ABI и восстанавливает прежнее значение. Bounded retry устранил наблюдавшийся `Couldn't open clipboard` в трёх повторных запусках обоих clipboard-тестов и последующем полном прогоне.
- `DuiEvent` с modifiers, composition range и SDL scancode имеет ABI size 80 байт; SDL byte offsets преобразуются в UTF-16. `KeyEventArgs.logicalKeyCode` получает SDL keycode, `physicalKeyCode` — scancode. OS key modifiers и маппинг SDL key codes покрыты косвенно, без синтеза системного keyboard input.
- Composition видна до commit, не меняет `TextBuffer`/binding, поддерживает CJK/emoji selection range и кириллицу без selection; пустой editing event, focus loss, unmount и editing commands очищают её.
- Матрица проверяет ASCII, кириллицу, emoji, CJK, Arabic, Hebrew, multiline, пустую и очень длинную строки, а также стабильность logical metrics на масштабах 1.0, 1.25, 1.5 и 2.0.
- Пустая строка имеет нулевую ширину и конечные неотрицательные metrics; учтён допустимый glyph overhang tight selection boxes за пределами advance width.
- Переключатель `Switch` двигает бегунок по дорожке: прогресс идёт от 0 к 1
  с easing, который замедляется к концу, и покоится на 1, когда состояние
  включено. Анимация идёт по таймеру Dart-событий, поэтому работает и в
  native backend, и в тестах; при закрытии окна дерево размонтируется и
  таймер анимации останавливается.
- Ползунок `Slider` тянется за указателем: бегунок едет под мышью, клик по
  дорожке ставит бегунок под курсором, а клавиатура двигает значение — стрелки
  на шаг, page-клавиши на десять шагов, Home и End на края диапазона.
  Значение всегда внутри диапазона и стоит на шаге, даже если пришло из
  связанной модели.
- Индикатор `ProgressBar` знает два режима: известный заливает дорожку на
  долю сделанного, а неопределённый едет сегментом по дорожке, пока длина
  задачи неизвестна. Сегмент едет на примитиве `ValueAnimation`, его проход
  начинается заново у конца дорожки, а выключение неопределённого режима
  останавливает анимацию.
- Разделитель `Separator` рисует одну линию через `drawLine`: горизонтальная
  линия идёт по ширине контрола, вертикальная — по высоте, обе стоят
  посередине контрола поперёк своего направления. Толщина и цвет линии —
  свойства контрола, а сам он почти не занимает места в раскладке.
- Свободное место делят `StackPanel` и `Box`: остаток панели уходит детям с
  флагом `isExpanding`, и дети после разделителя уезжают к краю. Панель
  без расширяющихся детей оставляет свободное место в конце, как и
  раньше, поэтому прежняя раскладка не изменилась.
- Краска фигуры несёт градиент и ореол: `Paint.gradient` (`LinearGradient`) заливает
  фигуру линейным градиентом вместо одного цвета, а `Paint.glow` (`Glow`)
  рисует вокруг её контура мягкий размытый ореол. Градиент и ореол живут
  в native: C ABI версии 8, `DuiPaint` получил поля градиента и ореола,
  а native-библиотека пересобрана.
- Панель делит свободное место вдоль своей оси: горизонтальная панель делит
  его между детьми с `expandsHorizontally`, вертикальная — между детьми с
  `expandsVertically`. Ребёнок, который просит о свободном месте поперёк
  оси панели, ничего не получает: поперёк оси панель и так отдаёт всю
  величину, и там решает выравнивание.
- `Box` ставит детей в ряд или в столбец: `homogeneous` даёт всем детям
  одинаковый размер по оси, `spacing` — промежуток между детьми, поля
  задаются `margins` или по сторонам, а горизонтальный `Box` зеркалится
  в дереве с направлением right-to-left. Перестановка ребёнка не
  размонтирует его: он сохраняет фокус, каретку и прокрутку.
- `WrapPanel` переносит детей по строкам: дети стоят в ряд, и новая строка
  начинается там, где следующий ребёнок уже не влезает в строку. Строка
  занимает размер самого высокого ребёнка, а положение ребёнка в строке
  задаёт его собственное выравнивание, как в GTK. `orientation` меняет
  строки на столбцы, `spacing` — промежуток между детьми в строке,
  `lineSpacing` — между строками. Дети, что просят о свободном месте вдоль
  оси панели, делят остаток строки, как в `Box`.
- `Canvas` ставит детей по их координатам: `Canvas.put` задаёт точку ребёнка,
  `Canvas.setLeft` и `Canvas.setTop` — сторону точки, а `Canvas.setWidth` и
  `Canvas.setHeight` — размер. Холст меряет общий прямоугольник детей и
  ничего не раскладывает: ребёнок без размера оставляет тот, о котором просит
  сам, а его поле отодвигает его от заданной точки. Ребёнок, что стоит за
  краем холста, режется его краем, как дети любого контейнера GTK.
- `UniformGrid` делит свою комнату на равные ячейки: `columns` и `rows` говорят,
  сколько ячеек, а нулевой счёт значит, что сетка считает его по детям — одни
  колонки дают строки, одни строки дают колонки, а без обоих каждый ребёнок
  стоит в своей строке. `spacing` держит ячейки друг от друга, а дети
  заполняют свою ячейку: их собственное выравнивание решает, где они стоят в
  ней. Ячейка без предела по размеру берёт размер самого большого ребёнка.
- `SelectableLabel` — метка, у которой текст можно выбрать и скопировать, по
  образцу выбираемой метки GTK: указатель выбирает часть текста, выбор стоит
  под текстом, а метка берёт фокус, поэтому клавиатура её достаёт. `Ctrl+A`
  выбирает весь текст, `Ctrl+C` и `Ctrl+Insert` копируют выбранное в буфер
  обмена. Выбор — это `TextSelection` в смещениях кодовых единиц UTF-16, как
  выбор в поле ввода, и `selectedText` отдаёт сам выбранный текст. Смена
  текста подрезает выбор, чтобы он не вышел за текст.
- `PasswordBox` — поле, что прячет свой текст: вместо каждого знака текста
  поле рисует маску, и маска стоит там, где стояли знаки, поэтому каретка и
  выбор остаются на своих местах. Маску задаёт крючок `maskCharacter` у
  `TextEditor`, а `mask` у `PasswordBox` меняет её знак; нулевая маска
  показывает текст как есть. Текст поля остаётся в контроле, но в дерево
  семантики он не попадает, поэтому экранный диктор пароль не читает.
- `RichText` — текст, у которого части имеют свой вид: текст — это дерево
  `TextSpan`, и каждый span держит текст своей части и вид этой части. Span
  под другим span'ом берёт вид того, кто его держит, поэтому span говорит
  только о том, что меняет: `bold`, `italic` и `underline` отвечают `true`,
  `false` или ничем, а ничем значит «как у того, кто выше». `color` span'а
  побеждает цвет контрола. Span с `href` — это ссылка: клик по ней зовёт
  `onLinkActivated` с целью ссылки, а указатель стоит над ссылкой рукой.
  Разметка текста дошла до native: SkParagraph умеет span'ы, поэтому в
  структуру опций раскладки добавлен список span'ов, а новая функция
  `dui_text_layout_span_at` ищет span под точкой.
- `Document` — модель документа с разметкой: текст документа — одна строка, а всё
  остальное лежит на ней диапазонами. `Document` (`lib/src/document.dart`)
  владеет `TextBuffer`, таблицей имён (`TextTagTable`), таблицей якорей
  (`TextMarkTable`), списком блоков (`DocumentBlock`), списком диапазонов
  разметки (`TextStyleRange`) и списком объектов (`TextEmbed`). Вид части
  текста — `TextStyle` (`lib/src/text_style.dart`): свойства отвечают `true`,
  `false` или ничем, а ничем значит «как вокруг»; неизвестные свойства вид
  держит и не теряет. Место в документе — `TextIter`
  (`lib/src/text_iter.dart`): неизменяемое, переступает пару суррогата и знает
  блок, вид, теги и якоря своего места. Диапазоны едут вместе с текстом: текст,
  написанный в начале диапазона, входит в него, а написанный в конце — нет
  (правило GTK); блок растёт с обеих сторон, а объект не берёт текста вовсе.
  Отмена разметки лежит в том же стеке, что и отмена текста, поэтому порядок
  отмены общий.
- `TextBuffer` (`lib/src/text_buffer.dart`) научился говорить о правке: новая
  `TextBufferChange` (место правки, ушедший текст, пришедший текст и вид
  изменения — сделано, взято назад, возвращено) и слушатель
  `addChangeListener`. Программа, что следит за текстом поля, теперь слышит и
  место правки. Стек отмены буфера стал доступен для своих записей:
  `pushUndo`.
- Формат файла документа и сборка: `DocumentCodec`
  (`lib/src/document_codec.dart`) — база для чужих форматов, от неё
  `DocumentImporter` (`format`, `canRead`, `read`) и `DocumentExporter`
  (`format`, `write`), а форма, что читает и пишет, делает оба. `DocumentFormat`
  (`lib/src/document_format.dart`) — каноничный JSON документа: `format`,
  `version`, `text`, `tags`, `ranges`, `blocks`, `embeds`, `marks`,
  `attributes`; неизвестный тип блока, неизвестный атрибут и неизвестное
  свойство вида переживают путь через набор без потерь. `DocumentBuilder`
  (`lib/src/document_builder.dart`) — способ писать документ: текст, блоки,
  теги и объекты держатся в шаге, и импортёр не считает смещения руками.
  Готовы `MarkdownCodec` (`lib/src/markdown_codec.dart`) и `HtmlCodec`
  (`lib/src/html_codec.dart`): читают и пишут заголовки, абзацы, списки,
  цитаты, куски кода, разделители, а также жирный, курсив, код и ссылки.
- `TextView` — контрол документа (`lib/src/text_view.dart`): он
  держит `Document` и показывает его блоки один под другим. Каждый блок —
  абзац раскладки текста, а диапазоны документа, что попали в блок, становятся
  span'ами абзаца; атрибуты блока дают размер шрифта (заголовок больше
  абзаца), семейство шрифта (кусок кода — моноширинный), отступ (цитата и
  пункт списка) и поле после блока. Каретка и выбор — каретка и выбор буфера
  документа: указатель ставит каретку и тянет выбор, клавиши двигают каретку,
  удаляют, печатают, отменяют и возвращают правку, а Enter делит блок на два.
  Полоса прокрутки появляется, когда документ не влезает, и колесо мыши
  прокручивает документ. `readOnly` не даёт изменить документ.
- Команды правки: `Document.toggleTag` — тумблер тега (жирный, курсив,
  подчёркивание, зачёркивание, моноширинный) и `Document.isTagActive` —
  состояние команды; `Document.setHeadingLevel`, `toggleQuote`, `toggleList` —
  команды блоков; `Document.removeMarkup` — снятие разметки с выбранного
  текста. Теги набора приходят со своим видом: `strong` — жирный, `emphasis` —
  курсив, `underline` — подчёркивание, `strike` — зачёркивание, `code` —
  моноширинный. Каретка без выделения берёт тег на ожидание: тег ждёт в
  каретке пустым диапазоном, и буквы, что приходят туда, берут его с собой —
  так же, как отложенная метка в редакторе кода.
- Команды письма у `TextView`: `toggleBold`, `toggleItalic`, `toggleUnderline`,
  `toggleStrikethrough`, `toggleCode`, `setHeadingLevel`, `toggleQuote`,
  `toggleBulletList`, `toggleOrderedList` и `removeMarkup`, — и состояние
  команд `isBold`, `isItalic`, `isUnderlined`, `isStrikethrough`, `isCode`,
  `isQuote`, `isBulletList`, `isOrderedList` и `headingLevel` для панели
  программы. Клавиши: Ctrl+B — жирный, Ctrl+I — курсив, Ctrl+U —
  подчёркивание, Ctrl+E — моноширинный, Ctrl+Shift+X — зачёркивание,
  Ctrl+Alt+1…6 — заголовок, Ctrl+Shift+7 — нумерованный список, Ctrl+Shift+8 —
  список с точками. Команды ничего не меняют у контрола, который нельзя
  менять.
- `Image` показывает картинку в своём прямоугольнике: размер контрола
  равен размеру картинки в логических единицах (пиксели делятся на
  масштаб окна), а режим `ImageFit` решает, как картинка занимает
  прямоугольник: `contain` и `cover` сохраняют пропорции, `fill`
  растягивает картинку, `none` оставляет её размер, а `scaleDown` не
  увеличивает маленькую картинку. Картинка, которая не помещается,
  обрезается по краям своего прямоугольника. Байты PNG декодирует
  backend окна, и картинку, которую декодировал сам контрол, он же
  освобождает.
- Картинку можно взять с диска: источник `FileImageSource` отдаёт путь,
  окно читает файл, а контрол показывает картинку, когда файл прочитан.
  Ошибка чтения или декодирования не роняет раскладку: она попадает в
  свойство `error` контрола, и он ничего не рисует.
- Векторная картинка рисуется из разметки SVG: разборщик на Dart
  понимает фигуры, контуры со всеми командами, группы, трансформации,
  цвета, прозрачность и `viewBox`, а картинка из файла с разметкой
  читается как картинка. Вектор рисуется через `drawPath`, поэтому
  он резкий при любом масштабе экрана. Правило заливки even-odd,
  узоры штриха, текст, градиенты и фильтры не поддержаны.
- `Label` на Windows получает реальные SkParagraph metrics, переносит длинный текст по доступной ширине и рисует тот же native layout.
- Цвет не пересоздаёт layout; text, fontSize, alignment, maxWidth, scale и factory вызывают замену с disposal предыдущего layout.
- Native text handles измеряют ASCII, кириллицу и emoji, возвращают UTF-16 hit-test/caret/selection geometry и рисуются в активном SDL/Skia frame.
- Полный `python tools/bootstrap_native.py` успешно пересобирает Skia/SkParagraph и native library.
- Paragraph smoke на Windows измеряет `ASCII, кириллица` через SkParagraph: width 124.945, height 21.
- Native smoke автоматически выполняет 3 event iterations: scale 2.0, logical 320×200, physical 640×400, scheduled=2, layout=2, painted=2, presented=2.
- После устранения повторного resize того же размера native text gallery smoke выполняет 3 event iterations и рисует 1 кадр: scale 2.0, logical 960×800, physical 1920×1600, scheduled=1, layout=1, painted=1, presented=1.
- TextBox smoke через `--textbox --smoke` рисует composition, обычный selection и caret в отдельных кадрах, проверяет `Smoke か😀`, mouse caret и captured drag, затем завершается после 3 кадров: logical 760×590, physical 1520×1180, scheduled=4, layout=6, painted=4, presented=4. Два дополнительных layout pass выполняет централизованный input hit-testing.
- Diagnostics базового native smoke на Windows: scale 2.0, logical 320×200, physical 640×400, scheduled=2, layout=2, painted=2, presented=2.
- Мигание окна при запуске устранено: native-окно создаётся скрытым и появляется вместе с первым кадром, поэтому пользователь не видит пустое окно системы с его фоном и размером. Проверено native-тестом `test/native_window_visibility_test.dart`: до первого кадра окно не на экране, после `beginFrame` и `present` — на экране, и хост показывает окно программы. Снимок экрана примера `example/native_aqua_theme.dart` показывает окно с содержимым.
- Окно отвечает, пока набор рисует каждый кадр: цикл событий ждёт SDL с нулевым таймаутом, когда кадр уже запланирован, поэтому очередь сообщений не копится и окно системы не уходит в «не отвечает». Проверено смоуком примера и native-тестом `test/native_event_loop_test.dart`.
- Перерисовка окна измерена: пример `example/native_aqua_theme.dart` в теме Jaguar занимал 99.3% одного ядра (около 4% в диспетчере задач на 24 ядрах) и рисовал весь кадр 60 раз в секунду; после того как окно стало рисовать только повреждённую область, процесс занимает 29.4% ядра (около 1.2% в диспетчере задач), а кадр стоит 8–9 мс вместо 23.8–33.9 мс. Разбор кадра: очистка 0.3 мс, копирование 0.6 мс, вызовы SDL 6–8 мс (в основном ожидание вертикальной синхронизации), растеризация Skia 15–20 мс (градиенты темы и размытия) и Dart-сторона 4.9 мс.
- Повреждённая область проверена тестами: первый кадр рисует всё окно, изменённый контрол — область вокруг себя, две изменённые кнопки — объединённую область, изменение вёрстки и смена темы — всё окно, а контрол вне области не рисуется; native-тест рисует окно по области и проверяет, что вне неё остаются пиксели предыдущего кадра.
- Кэш растеризованного вида проверен native-тестом `test/native_shape_cache_test.dart`: кэшированная фигура и та же фигура без кэша расходятся не больше чем на две единицы цвета, и только на сглаженных краях — покрытие сглаживания округляется в цвета фигуры раньше, чем цвета встретят пиксели окна; середина фигуры, фон и края без сглаживания совпадают в точности; фигура с режимом наложения рисуется заново каждый кадр и совпадает с прямой отрисовкой в точности; фигура, что переехала, держит те же пиксели на новом месте — тест рисует её с тенью и ореолом в одном окне на старом и на новом месте, а в другом окне рисует её на новом месте без кэша, и пиксели совпадают в тех же двух единицах цвета; окно читает свои пиксели (`dui_window_read_pixels`) и умеет включать и выключать кэш (`dui_window_set_cache_enabled`).
- Тень проверена native-тестом `test/native_shadow_test.dart`: тень стоит вокруг
  фигуры — пиксели рядом с ней темнее фона, а середина фигуры держит её цвет;
  тень фигуры, что пропускает пиксели под собой, остаётся под ней; тень в
  четвертинном размере и растянутая обратно отличается от прежней размытой тени
  на пару единиц цвета по краю; тень скруглённой фигуры доходит до её углов:
  тест считает пиксели тени в углу капсулы, что стоят вне её кривой, и без
  отдельных частей для углов их нет.
- Замеры прокрутки сделаны примером `example/native_scroll_benchmark.dart` на странице темы в стиле Blueprint (окно 960×640 при масштабе 2.0, 40 строк с кнопкой намерения): прокрутка на 24 пикселя давала 236 мс на кадр с кэшем и 47 мс без него, а после правки ключа кэша — 17 мс, то есть 60 кадров в секунду; перерисовка всего окна была 48 мс, а стала 16 мс. Тема Aqua красит контролы градиентом, а градиент бежит в координатах окна, поэтому место фигуры остаётся в ключе кэша и картинка контрола делается заново: её прокрутка идёт 71 мс на кадр. Кэш при этом не мешает: до проверки бюджета картинка фигуры делалась впустую, и прокрутка стоила 411 мс.
- Градиент фигуры больше не держит фигуру в ключе кэша: картинка фигуры в кэше держит градиент рядом с фигурой, поэтому картинка одна и та же, где бы фигура ни стояла. Замер: тема Aqua шла 64.7 мс на кадр прокрутки (15 кадров в секунду), стало 16.5 мс, то есть 60 кадров в секунду. Пиксели окна темы Aqua до правки и после неё совпали: снимки окна отличаются только в кнопке по умолчанию, что пульсирует.
- Живой ресайз окна измерен: пример `example/native_resize_benchmark.dart` меняет размер окна системы по-настоящему (`SDL_SetWindowSize`) и меряет время от смены размера до кадра, что показал новый размер. Шаг ресайза стоил 47 мс (среднее 47.1 мс, медиана 48.1 мс, максимум 62.4 мс), а окно красилось дважды на шаг (2.00 кадра на шаг): система присылает новый размер дважды — размер окна и размер его пикселей. После правки шаг стоит 27 мс (среднее 27.2 мс, медиана 27.3 мс, максимум 39.6 мс), а окно красится один раз на шаг (1.00 кадра на шаг).
- Native-слой измерен без набора: `tool/native_benchmark.dart` меряет начало кадра (поверхность окна), растеризацию фигур и вывод кадра (копирование пикселей в текстуру и показ). 40 фигур с кэшем: начало кадра 0.4 мс, растеризация 0.5 мс, вывод 17.4 мс — вывод ждёт вертикальную синхронизацию. С ресайзом перед кадром: начало кадра 2.1 мс (поверхность окна пересоздаётся на новом размере), растеризация 0.5 мс, вывод 5.0 мс.
- Правка живого ресайза проверена native-тестом `test/native_event_loop_test.dart`: окно красится один раз на ресайз — без правки тест видит две отрисовки на шаг.
- Прямая стратегия маршрутизации и события указателя проверены тестом `test/events_test.dart`: прямая стратегия отдаёт событие одному элементу, а остальные элементы дерева события не видят; окно говорит контролам, что указатель пришёл над ними и что ушёл, и состояние «указатель сверху» меняется вместе с событием.
- Контроллеры событий проверены тестом `test/events_test.dart`: контроллер слышит событие в своей фазе (захват, цель, всплытие), свои обработчики элемента слышат событие раньше его контроллеров, контроллер, взявший событие, останавливает распространение, один контроллер работает на нескольких элементах, контроллер окна слышит события дерева и попапов и переходит на новое содержимое окна, прямое событие не доходит до контроллеров предков, а туннельное событие идёт только вниз по дереву. Попап забирает клик, что пришёл мимо него, поэтому до фазы всплытия дело не доходит, а освобождённое окно больше не зовёт свои контроллеры.
- Контроллер перетаскивания проверен тестом `test/drag_controller_test.dart`: жест начинается с нажатия и кончается отпусканием, элемент берёт указатель на время жеста и отдаёт его, жест идёт за указателем, который ушёл из границ элемента, нажатие на потомка жест не начинает, запрещённый элемент не тащится, жест можно отменить, элемент, ушедший из дерева, отдаёт указатель и отменяет жест, а слушатель знает, насколько указатель прошёл. Полоса прокрутки и ползунок тащат бегунок через этот контроллер, и старые тесты их перетаскивания проходят.
- Жесты проверены тестом `test/gesture_test.dart`: жест узнаёт форму и забирает последовательность указателя, группа жестов соревнуется за указатель — выигравший забирает последовательность, а остальные отменяются; щелчок не признаётся драгом, драг начинается за порогом, жест не начинается на нажатии потомка и на запрещённом элементе, жест считает щелчки, жест не видит указатель, ушедший из элемента, а свайп отличает быстрый указатель от медленного.
- Смена темы проверена native-тестом `test/native_theme_change_test.dart`: после смены темы текст окна берёт новый цвет, и старый цвет текста на пикселях не остаётся; кнопка берёт новую заливку, а её текст — новый цвет; метрики текста при этом не меняются, а та же тема, что вернётся, возвращает и цвет текста. Тот же тест проверяет простой путь текста (`dui_draw_text`): цвет каждой отрисовки доходит до пикселей.
- Контроллер движения указателя проверен тестом `test/motion_controller_test.dart`: контроллер говорит о входе указателя и о выходе, говорит, насколько указатель прошёл, слышит указатель над потомками элемента, не слышит указатель чужого дерева и не входит снова, пока указатель внутри элемента; контроллер знает, что указатель над элементом, слушателя можно снять, а фазу контроллер не меняет. Панель получает события входа и выхода указателя, как и контрол, а запрещённый элемент не пускает указателя к своим детям.
- Тема Blueprint проверена тестами и снимком экрана: тема красит страницу, кольцо фокуса, текст, кнопку со всеми её состояниями, флажок, radio-кнопку, переключатель, поле ввода, карточку, разделитель, ссылку и меню; правило с предком красит текст кнопки по намерению, а заливка отмеченного состояния красит квадрат флажка и круг radio-кнопки; пример `example/native_blueprint_theme.dart` проверяет, что тема дошла до окна, кнопки, текста кнопки, флажка, поля и карточки, а кнопка переключения переводит окно на тёмную тему, и тёмная тема доходит до окна, кнопки и карточки.
- Варианты кнопки проверены тестом `test/button_variant_test.dart`: кнопка без варианта — solid и без класса; смена варианта вешает и снимает класс CSS; кнопка outline темы Blueprint без заливки, с рамкой темы и без тени, а кнопка minimal — без заливки и без рамки; каждое намерение темы красит и solid, и outline, и minimal — заливку, рамку, текст и состояния под указателем; порядок правил таблицы на кнопку не влияет: правило пары называет всё тело кнопки; смена варианта на живой кнопке перекрашивает и кнопку, и её текст; кнопка окна без solid-варианта не имеет заливки и не пульсирует; тёмная тема красит рамку и текст намерения светлыми цветами палитры; класс варианта достаёт только кнопку.
- Варианты кнопки проверены native-тестом `test/native_button_variant_test.dart` по пикселям окна: у minimal-кнопки нет ни заливки, ни рамки — синего намерения на окне нет вовсе; у outline-кнопки синяя рамка, а тело кнопки — страница программы; solid-кнопка залита синим намерения, и его на окне больше, чем рамки outline-кнопки; текст outline-кнопки синий, а белого текста на окне нет.
- Обрезка текста проверена тестом `test/ellipsize_test.dart`: кнопка режет текст своей метки, «…» встаёт в начале, в середине или в конце — как `GtkEllipsizeMode` в GTK; текст, что влезает, не режется; своё значение метки важнее значения кнопки; текст без обрезки переносится на несколько строк, а с обрезкой стоит на одной; правило темы (`label { ellipsize: end; }`) режет текст, а значение панели достаётся её контролам.
- Обрезка текста проверена native-тестом `test/native_ellipsize_test.dart`: обрезанный текст влезает в комнату и стоит на одной строке, текст без обрезки переносится на несколько строк, текст, что влезает, не берёт «…», срез в середине не берёт текст дважды, а три способа среза рисуют три разные картинки.
- Указатель списка и дерева проверен тестом `test/item_pointer_test.dart`: нажатие выбирает строку, отпускание говорит о щелчке, отпускание вне списка не говорит ничего, строка под указателем подсвечивается, пресс кнопки внутри строки не выбирает строку, а дерево говорит о щелчке узла. Тест темы проверяет, что тема Blueprint держит `hover-color` списка и дерева в светлой и тёмной темах.
- Наложение проверено тестом `test/overlay_test.dart`: главный потомок занимает всю область, наложение стоит в начале области и держит свой размер, выравнивание говорит, где оно стоит, а верхнее наложение забирает пресс под собой.
- Тост и слой тостов проверены тестом `test/toast_test.dart`: тост показывает заголовок, описание и кнопку, описание стоит под заголовком, а кнопка действия — в конце карточки; тема Blueprint красит тост карточкой с тенью, рамкой и скруглением (белая в светлой теме и тёмная в тёмной), заголовок тоста крупнее текста программы, а описание серее; карточка рисуется; нажатие кнопки действия вызывает действие; тост стоит внизу области в середине и выезжает из-под нижнего края; тосты стоят стопкой — новый снизу, старый над ним, с зазором стопки; стопка полна — тост ждёт в очереди и приходит, когда место освобождается; тост с высоким приоритетом приходит сразу и занимает место самого старого тоста; у каждого тоста стопки своё время, а тост, что показали снова, начинает время заново; Escape убирает новейший тост, а программа слышит об уходе тоста.
- Модель документа проверена тестом `test/document_test.dart` (21 проверка): диапазон едет с текстом, что пришёл перед ним; текст, написанный в конце диапазона, остаётся вне его, а написанный в начале — входит в него; диапазон, что держал ушедший текст, держит пришедший на его месте; отмена возвращает диапазон вместе с текстом; отмена и повтор разметки работают и стоят в общем с текстом порядке; вид места — это вид тега, а потом свой вид поверх; блок растёт с текстом, написанным в его конце; объект уезжает от текста, написанного в его месте; якоря двигаются с текстом и держат гравитацию; `TextIter` знает знак и текст своего места, переступает пару суррогата и обрезает выход за текст; `TextStyle` держит неизвестные свойства и не теряет их при слиянии; таблица имён говорит о смене; буфер говорит о месте правки, о ушедшем и пришедшем тексте и о виде изменения.
- Формат файла и чужие форматы проверены тестом `test/document_format_test.dart` (15 проверок): файл держит текст и блоки; документ проходит через файл и возвращается тем же — текст, блоки, теги, вид, цвет, якоря и объекты; неизвестный тип блока, неизвестный атрибут и неизвестное свойство вида выживают; читатель отличает свой формат от чужого; сборщик пишет блоки, теги и объекты и держит их на своих местах; читатель Markdown читает блоки (заголовок, абзац, список, цитата, код) и знаки текста (жирный, курсив, код, ссылка), писатель пишет блоки назад, а текст проходит через читателя и писателя без правок; то же самое для HTML — блоки, знаки, ссылка, картинка и узнавание файла по байтам.
- Контрол документа проверен тестом `test/text_view_test.dart` (16 проверок): блоки стоят друг под другом, заголовок больше абзаца, клик ставит каретку, протяжка выбирает текст, печать идёт в документ, Enter делит блок, отмена возвращает правку, Ctrl+A выбирает всё, read-only не даёт печатать, полоса прокрутки появляется, когда документ не влезает. Пример `example/native_text_view.dart` показывает документ с заголовком, абзацем, цитатой и пунктом списка: смоук проверяет, что блоки и разметка на месте, что печать доходит до документа, что отмена возвращает правку, и рисует 3 кадра.
- Команды правки проверены тестом `test/document_commands_test.dart` (11 проверок): тумблер тега добавляет тег к выбранному тексту и снимает его, тег набора приходит со своим видом, каретка берёт тег на ожидание и буквы, что приходят туда, берут его с собой, повтор команды снимает ожидание, заголовок меняет вид блока и его уровень, цитата включается и выключается, список с точками и список со счётом включаются и выключаются, команда берёт все блоки выделения, разметка снимается с выбранного текста, отмена возвращает и команду разметки, и команду блока. Контрол проверен тестом `test/text_view_test.dart` (16 проверок): Ctrl+B делает текст жирным, Ctrl+I — курсивным, Ctrl+Alt+1 — заголовком, Ctrl+Shift+8 — пунктом списка, команды контрола меняют разметку, а контрол, который нельзя менять, не меняет ничего.

- Релиз 0.4.0 собран под ABI 14: библиотеки всех трёх платформ пересобраны (Windows x64 локально, Linux x64 и macOS arm64 в прогоне CI `48838204624`), лежат в `build/dist/`, а дистрибуция `../duix-publish` проходит `dart pub publish --dry-run` без единого предупреждения; библиотека из самой дистрибуции грузится и шейпит текст — «dui_native ABI 14 loaded from ..\duix-publish\native\bin\windows-x64\dui_native.dll, shaped width 93.4».

### 3.3. Основные файлы

```text
lib/dui.dart                         — публичный Dart API с явными exports
lib/native.dart                      — публичный native API
lib/icons.dart                       — публичный API наборов иконок
lib/src/application.dart             — Application
lib/src/window.dart                  — Window и native host-контракты
lib/src/clipboard.dart               — ClipboardHandler и стандартные MIME types
lib/src/file_dialog.dart             — standalone FileDialog и backend contract
lib/src/frame_scheduler.dart         — invalidate coalescing, layout/paint passes и counters
lib/src/animation.dart               — ValueAnimation: число, которое едет к другому значению
lib/src/focus_manager.dart           — FocusManager
lib/src/focus_decoration.dart        — общий focus ring: прямоугольное и капсульное кольцо
lib/src/ui_element.dart              — UIElement, Control и WindowHost lifecycle
lib/src/controls.dart                — compatibility barrel для контролов
lib/src/content_control.dart         — ContentControl и content notifications
lib/src/control_template.dart        — ControlTemplate и ContentPresenter
lib/src/template_part.dart            — TemplatePart: именованная часть контрола, которую размещает шаблон
lib/src/styles.dart                  — типизированные Style и DuiSetter
lib/src/state_value.dart             — StateValue: значение, зависящее от состояния контрола
lib/src/theme.dart                   — Theme и ThemeToken: стили темы и именованные значения
lib/src/aqua_theme.dart              — готовые темы Jaguar: светлая, тёмная и токен акцента
lib/src/blueprint_theme.dart         — готовая тема Blueprint: палитра, таблица стилей CSS и токен акцента
lib/src/css.dart                    — таблица стилей CSS: правила, селекторы, вес и каскад
lib/src/css_property.dart           — свойства CSS набора: типы контролов, свойства и разбор значений
lib/src/control_look.dart             — ControlLook: градиент, блик и тень тела контрола
lib/src/semantics.dart              — SemanticsRole, SemanticsState, SemanticsNode, SemanticsTree
lib/src/button.dart                  — Button и persistent template
lib/src/button_variant.dart          — ButtonVariant: solid, outline и minimal кнопки
lib/src/label.dart                   — Label
lib/src/hyperlink.dart               — Hyperlink: текст-ссылка с кликом, фокусом и подчёркиванием
lib/src/text_rendering.dart          — общий миксин раскладки текста для контролов
lib/src/group_box.dart               — GroupBox: контейнер с заголовком вокруг содержимого
lib/src/list_model.dart              — ListModel: данные списка и изменения предметов
lib/src/filter_model.dart            — FilterModel: видимые предметы и перевод их номеров
lib/src/list_view.dart               — ListView и ListBox: список с цепочкой моделей
lib/src/combo_box.dart               — ComboBox: поле с выпадающим списком в popup-слое
lib/src/menu.dart                   — Menu и MenuItem: меню с пунктами
lib/src/popup_menu.dart             — PopupMenu и ContextMenu: меню в popup-слое
lib/src/menu_bar.dart               — MenuBar и MenuBarItem: полоса меню программы
lib/src/header_bar.dart             — HeaderBar: шапка окна со слотами, центром и кнопками окна
lib/src/platform.dart               — PlatformFamily: семейство системы (macOS, Windows, прочие)
lib/src/tree_node.dart              — TreeNode: узел дерева со значением и детьми
lib/src/tree_view.dart              — TreeView: дерево с раскрытием узлов
lib/src/item_signals.dart           — общий контракт сигналов: щелчок, двойной щелчок, выбор
lib/src/item_pointer.dart            — указатель контрола с предметами: жест щелчка, строка под указателем
lib/src/overlay.dart                — Overlay: контейнер, что кладёт детей друг на друга
lib/src/split_view_base.dart        — SplitViewBase: общая механика двух видов сплит-view
lib/src/split_handle.dart           — SplitHandle: тонкая граница между частями, которую тянут
lib/src/navigation_split_view.dart  — NavigationSplitView: окно с сайдбаром и содержимым
lib/src/overlay_split_view.dart     — OverlaySplitView: содержимое с панелью поверх него
lib/src/breakpoint.dart               — Breakpoint, BreakpointCondition и BreakpointSetter: условие и значения
lib/src/breakpoint_view.dart          — BreakpointView: вид, что меняет состояние виджетов по размеру окна
lib/src/command.dart                 — Command и CallbackCommand: действие программы
lib/src/hotkey.dart                   — Hotkey и HotkeyRegistry: сочетание клавиш и реестр
lib/src/cursor.dart                   — Cursor: формы, которые знает система
lib/src/undo_stack.dart               — UndoStack и UndoRecord: стек изменений, которые можно отменить
lib/src/icon_theme.dart               — IconTheme, IconData и IconWeight: тема именованных иконок
lib/src/icons/phosphor.dart           — набор иконок Phosphor (MIT) в начертании regular
lib/src/tab_control.dart               — TabControl и Tab: страницы тетради под заголовками
lib/src/data_grid.dart                 — DataGrid и DataGridColumn: таблица с колонками, сортировкой, выбором и прокруткой

lib/src/toast.dart                  — Toast и ToastOverlay: карточка-уведомление и слой, что её показывает
lib/src/toast_priority.dart        — ToastPriority: приоритет тоста в слое тостов
lib/src/text_box.dart                — TextBox, editing, scrolling и IME
lib/src/text_editor.dart             — общий каркас редактирования: буфер, команды, composition, мышь и IME
lib/src/text_area.dart                — TextArea: многострочный ввод, перенос по словам и вертикальная прокрутка
lib/src/checkable.dart                — общее ядро флажков: состояние, метка, клавиатура и семантика
lib/src/checkbox.dart                 — CheckBox: два состояния, галочка и текст метки
lib/src/radio_button.dart             — RadioButton: кнопка группы с кружком и точкой
lib/src/radio_group.dart              — RadioGroup: выбор группы, focus scope и стрелки по кнопкам
lib/src/switch.dart                   — Switch: дорожка и бегунок с анимацией
lib/src/slider.dart                   — Slider: дорожка, бегунок и диапазон значений
lib/src/progress_bar.dart             — ProgressBar: доля сделанного и едущий сегмент
lib/src/separator.dart                — Separator: тонкая линия между частями раскладки
lib/src/spacer.dart                   — Spacer: пустое место, которое берёт остаток панели
lib/src/drawable_image.dart           — DrawableImage и ImageFactory: API картинок для backend
lib/src/image.dart                    — Image и Icon: контролы, которые показывают картинку
lib/src/file_reader.dart              — FileReader: чтение файлов окном
lib/src/picture.dart                  — Picture и RasterPicture: картинка для контрола
lib/src/svg.dart                      — разборщик SVG и SvgPicture: картинка из фигур
lib/src/border.dart                  — Border
lib/src/colors.dart                  — Colors
lib/src/panel.dart                   — Panel и ElementChildrenList
lib/src/box.dart                     — Box: ряд или столбец по образцу GtkBox
lib/src/stack_panel.dart             — StackPanel
lib/src/dock_panel.dart              — Dock, DockPanel и last-child-fill
lib/src/grid.dart                    — GridLength, definitions и Grid layout
lib/src/properties.dart              — свойства и bindings
lib/src/observable.dart              — observable primitives
lib/src/observable_collection.dart   — ObservableCollection и события изменений
lib/src/items_control.dart           — ItemsControl и VirtualizingStackPanel
lib/src/events.dart                  — routed events и их аргументы
lib/src/controllers/                 — контроллеры событий и жестов
lib/src/controllers/event_controller.dart — EventPhase, EventHost и EventController
lib/src/controllers/drag_controller.dart — DragController: контроллер перетаскивания
lib/src/controllers/motion_controller.dart — MotionController: контроллер движения указателя
lib/src/controllers/gesture.dart — GestureController: база жеста, группа жестов и фазы жеста
lib/src/controllers/click_gesture.dart — ClickGesture: жест щелчка
lib/src/controllers/drag_gesture.dart — DragGesture: жест перетаскивания
lib/src/controllers/swipe_gesture.dart — SwipeGesture: жест свайпа
lib/src/drawing.dart                 — DrawingContext
lib/src/path.dart                    — Path и команды контура
lib/src/text_buffer.dart              — UTF-16 text/selection model и команды
lib/src/text_layout.dart             — текстовый контракт, cache key и общий кэш раскладки
lib/src/ellipsize.dart                — Ellipsize: none, start, middle и end
lib/src/geometry.dart                — FlowDirection, выравнивание и геометрия
lib/src/headless_text_layout.dart    — deterministic headless text layout
lib/src/native/native_bindings.dart  — FFI
lib/src/native/native_text_layout.dart — SkParagraph TextLayout backend
lib/src/native/sdl_skia_host.dart    — SDL/Skia Dart host
lib/src/native/file_reader.dart      — чтение файлов диска через dart:io
native/include/dui_native.h          — C ABI
native/src/dui_native.cpp            — SDL3 + Skia backend
native/src/uia_windows.h            — снимок дерева семантики для моста UI Automation
native/src/uia_windows.cpp          — мост Windows UI Automation: поставщик IRawElementProvider
native/src/file_dialog_macos.mm      — macOS NSOpenPanel и SDL NSWindow parent
native/src/paragraph_smoke.cpp       — SkParagraph smoke-проверка
native/CMakeLists.txt                — нативная сборка; Linux требует pkg-config и GTK 4.10+ (`libgtk-4-dev`)
tools/bootstrap_native.py            — зависимости и сборка
tools/package.py                    — install-правила, разбор зависимостей, воспроизводимый бандл, папка дистрибуции
tool/verify_native.dart             — сквозная проверка бандла: загрузка библиотеки и shaping
tool/native_benchmark.dart           — замер частей кадра native-слоя
tool/verify_uia.ps1                — чтение дерева UI Automation окна
tool/verify_published.dart          — загрузка библиотеки из папки дистрибуции (проверка опубликованного пакета)
bin/setup_native.dart               — копирование нативной библиотеки рядом с exe собранного приложения
README.md                           — quick start, порядок поиска библиотеки, сборка и публикация (английский)
CHANGELOG.md                        — журнал изменений пакета (английский)
LICENSE                             — MIT
doc/widgets.md                      — как написать новый виджет (английский)
doc/themes.md                       — как написать тему (английский)
doc/usage.md                        — использование библиотеки: дерево, свойства, привязки, события, модели (английский)
doc/app.md                          — построение приложения: окно, хост, состояние, буфер обмена, тесты (английский)
doc/controls.md                     — каталог виджетов набора с их свойствами (английский)
doc/deployment.md                   — native-библиотека, сборка, бандл, публикация, CI (английский)
doc/roadmap.md                      — что сделано, что дальше и известные ограничения (английский)
example/native_counter.dart          — нативный интерактивный пример
example/native_open_file_dialog.dart — системный Windows/Linux/macOS open-file dialog
example/native_aqua_button.dart      — Aqua style/template, hover/pressed и smoke
example/native_css_theme.dart       — окно, вид которого задан таблицей стилей CSS
example/native_blueprint_theme.dart — окно в теме Blueprint и его smoke
example/native_scroll_benchmark.dart — замер кадра при прокрутке страницы темы
example/native_resize_benchmark.dart  — замер живого ресайза окна
example/native_smoke.dart            — native smoke с автоматическим завершением
example/native_text_gallery.dart     — Unicode/HiDPI text gallery и её smoke-режим
example/native_textbox.dart          — интерактивная проверка TextBox и smoke-режим
example/native_textarea.dart         — интерактивная проверка TextArea и smoke-режим
example/native_checkbox.dart         — интерактивная проверка CheckBox и smoke-режим
example/native_radio_button.dart     — интерактивная проверка RadioButton и группы и smoke-режим
example/native_switch.dart           — интерактивная проверка Switch и smoke-режим
example/native_slider.dart           — интерактивная проверка Slider и smoke-режим
example/native_progress.dart          — интерактивная проверка ProgressBar и smoke-режим
example/native_separator.dart         — интерактивная проверка Separator и smoke-режим
example/native_hyperlink.dart        — интерактивная проверка Hyperlink и smoke-режим
example/native_group_box.dart        — интерактивная проверка GroupBox и smoke-режим
example/native_list_view.dart        — интерактивная проверка ListView и ListBox и smoke-режим
example/native_combo_box.dart         — интерактивная проверка ComboBox и smoke-режим
example/native_menu.dart               — интерактивная проверка меню и smoke-режим
example/native_menu_bar.dart           — интерактивная проверка MenuBar и smoke-режим
example/native_cursor.dart           — интерактивная проверка формы указателя и smoke-режим
example/native_tree_view.dart           — интерактивная проверка TreeView и smoke-режим
example/native_spacer.dart            — интерактивная проверка Spacer и smoke-режим
example/native_box.dart               — интерактивная проверка Box и smoke-режим
example/native_image.dart             — интерактивная проверка Image и Icon и smoke-режим
example/assets/owl.png                 — картинка, которую пример читает с диска
example/assets/owl.svg                 — векторная картинка, которую пример читает с диска
example/native_frame_benchmark.dart  — idle CPU и async invalidate latency
example/native_items_control.dart    — список 100 000 элементов и virtualization smoke
example/native_scroll_viewer.dart   — ScrollViewer, прокрутка и smoke
example/native_accessibility.dart   — окно с семантикой для проверки моста UI Automation
example/native_graphics.dart         — пути, тени и режимы наложения
example/native_template_parts.dart   — шаблоны, размещающие части TextBox и ScrollViewer
example/native_flow_direction.dart   — окно с направлением раскладки right-to-left
example/native_split_view.dart       — окно с сайдбаром и панелью поверх содержимого
example/native_breakpoint_view.dart   — окно, что меняет ширину сайдбара по брейкпойнту
example/native_commands.dart         — кнопка, пункт меню и горячая клавиша одного действия
example/native_data_grid.dart        — интерактивная проверка DataGrid и smoke-режим

test/                                — автоматические тесты
test/text_box_measurement_test.dart — измерение TextBox по метрикам раскладки
test/dispose_test.dart              — recursive dispose элементов и поддеревьев
test/semantics_test.dart            — дерево семантики, фокус и выделение
test/path_test.dart                 — контуры пути и paint
test/template_parts_test.dart        — части шаблона у TextBox и ScrollViewer
test/flow_direction_test.dart        — направление раскладки: наследование, зеркалирование, right-to-left
test/text_area_test.dart              — многострочный ввод: перенос по словам, прокрутка и навигация по строкам
test/native_text_area_test.dart       — перенос по словам в SkParagraph и правка многострочного поля
test/checkbox_test.dart               — флажок: состояния, связь с моделью, клавиатура и рисование
test/radio_button_test.dart           — группа radio: выбор, стрелки, focus scope и семантика
test/switch_test.dart                 — переключатель: состояния, анимация, клавиатура и семантика
test/slider_test.dart                 — ползунок: диапазон, шаг, drag бегунка и клавиатура
test/progress_bar_test.dart           — индикатор работы: доля сделанного и едущий сегмент
test/separator_test.dart              — разделитель: линия в обе направления, толщина и цвет
test/hyperlink_test.dart             — ссылка: активация, фокус, подчёркивание и семантика
test/group_box_test.dart             — контейнер с заголовком: рамка, разрыв края и семантика
test/list_model_test.dart            — модель списка: данные и изменения предметов
test/filter_model_test.dart          — модель фильтра: видимые предметы и перевод номеров
test/list_view_test.dart             — список: выбор, клавиатура, выделение и рамка
test/combo_box_test.dart              — поле со списком: выбор, клавиатура и popup-слой
test/menu_test.dart                   — меню: выбор, клавиатура, popup-слой и контекстное меню
test/tree_view_test.dart               — дерево: раскрытие узлов, клавиатура и выбор
test/item_signals_test.dart            — сигналы списка и дерева: щелчок, двойной щелчок и выбор
test/item_pointer_test.dart            — указатель списка и дерева: выбор строки, щелчок, подсветка и кнопка в строке
test/spacer_test.dart                 — пустое место: остаток панели и делёж остатка
test/box_test.dart                    — бокс: раскладка, поля, порядок детей и перестановка
test/image_test.dart                  — картинка и иконка: размер, режимы вписывания и декодирование
test/svg_test.dart                     — разбор SVG: фигуры, контуры, группы, трансформации и цвета
test/native_text_direction_test.dart — направление абзаца на native backend
test/native_graphics_test.dart      — путь, тень и наложение на native backend
test/native_packaging_test.dart     — порядок поиска библиотеки и раскладка install-дерева
test/native_scroll_viewer_test.dart — drag полосы прокрутки и клавиатура на native backend
test/native_theme_change_test.dart — смена темы: цвет текста на пикселях окна и метрики текста
test/native_thread_safety_test.dart — несколько изолят одновременно используют native-слой
test/native_window_visibility_test.dart — окно на экране только вместе с первым кадром
test/css_test.dart                  — слой CSS: тип, id, класс, состояние, вес правила и разбор
test/blueprint_theme_test.dart       — тема Blueprint: цвета контролов, намерения и страница
test/native_shape_cache_test.dart   — кэш растеризованного вида: пиксели фигуры, фигура на новом месте, режим наложения и чтение пикселей окна
test/paint_damage_test.dart        — повреждённая область окна: первый кадр, область контрола, объединение, смена темы
test/gesture_test.dart              — жесты: щелчок, перетаскивание, свайп и соревнование жестов в группе
test/ellipsize_test.dart            — обрезка текста: режимы, наследование и правило темы
test/native_ellipsize_test.dart     — обрезка текста на native backend: метрики раскладки и пиксели окна
test/navigation_split_view_test.dart — навигационный сплит: ширина сайдбара, граница и схлопывание
test/overlay_split_view_test.dart  — оверлей-сплит: панель налезает на содержимое, анимация и границы
test/breakpoint_view_test.dart        — брейкпойнты: условия, сеттеры и возврат прежнего значения
test/command_test.dart                — команда, горячая клавиша и реестр сочетаний
test/command_control_test.dart         — команда в дереве: окно, кнопка и пункт меню
test/header_bar_test.dart             — шапка окна: слоты, истинный центр, кнопки окна и drag-регионы
test/window_frame_test.dart           — рамка окна: скругление корневого слоя, линия вокруг окна и хост

dart_test.yaml                       — объявление тегов clipboard и native, concurrency: 1
.github/workflows/ci.yml            — CI: Dart на трёх ОС и best-effort native job
```

### 3.4. Команды

```bash
dart pub get
dart format lib example test
dart analyze
dart test
dart test --exclude-tags clipboard
dart test --exclude-tags clipboard,native
dart test --tags native --exclude-tags clipboard
dart run example/counter.dart
dart run example/native_open_file_dialog.dart --diagnostics
dart run example/native_aqua_button.dart --diagnostics
dart run example/native_aqua_button.dart --smoke --diagnostics
dart run example/native_frame_benchmark.dart
dart run example/native_resize_benchmark.dart
dart run tool/native_benchmark.dart --shapes 40
dart run tool/native_benchmark.dart --shapes 40 --resize
dart run example/native_items_control.dart
dart run example/native_items_control.dart --smoke --diagnostics
dart run example/native_scroll_viewer.dart --smoke --diagnostics
dart run example/native_textarea.dart --smoke --diagnostics
dart run example/native_checkbox.dart --smoke --diagnostics
dart run example/native_radio_button.dart --smoke --diagnostics
dart run example/native_switch.dart --smoke --diagnostics
dart run example/native_slider.dart --smoke --diagnostics
dart run example/native_progress.dart --smoke --diagnostics
dart run example/native_separator.dart --smoke --diagnostics
dart run example/native_spacer.dart --smoke --diagnostics
dart run example/native_box.dart --smoke --diagnostics
dart run example/native_image.dart --smoke --diagnostics
dart run example/native_theme.dart --smoke --diagnostics
dart run example/native_aqua_theme.dart --smoke --diagnostics
dart run example/native_css_theme.dart --smoke --diagnostics
dart run example/native_combo_box.dart --smoke --diagnostics
dart run example/native_menu.dart --smoke --diagnostics
dart run example/native_tree_view.dart --smoke --diagnostics
dart run example/native_accessibility.dart --seconds=90
dart run example/native_graphics.dart --smoke --diagnostics
powershell -ExecutionPolicy Bypass -File tool/verify_uia.ps1 -ProcessId <pid>
```

Про `--exclude-tags clipboard`: четыре native clipboard-теста работают с реальным
системным clipboard и падают, если буфер удерживает другой процесс. Раньше их
исключали шаблоном `dart test --name '^(?!.*clipboard).*$'`, но Windows-оболочка
съедает символ `^` до запуска Dart, и шаблон деградировал до «совпадает всё» —
исключения не происходило. Теперь используется тег `clipboard`, объявленный в
`dart_test.yaml`.

Нативная проверка и сборка:

```bash
python tools/bootstrap_native.py --check
python tools/bootstrap_native.py
python tools/bootstrap_native.py --run
python tools/bootstrap_native.py --smoke
python tools/bootstrap_native.py --smoke --diagnostics
python tools/bootstrap_native.py --text-gallery
python tools/bootstrap_native.py --text-gallery --smoke --diagnostics
python tools/bootstrap_native.py --textbox
python tools/bootstrap_native.py --textbox --smoke --diagnostics
```

Упаковка и проверка зависимостей:

```bash
python tools/package.py                  # install + проверка зависимостей + бандл + сквозная проверка
python tools/package.py --check-only     # только состав runtime-зависимостей
python tools/package.py --skip-install   # бандл из каталога сборки, без install-правил
python tools/package.py --dist           # папка дистрибуции пакета в build/publish
cmake --install native/build --prefix build/release/install-tree
dart run duix:setup_native .            # копирование библиотеки рядом с exe (для собранных приложений)
```

Бандл собирается в `build/release/dui_native-<version>-<platform>-<arch>/` и
рядом с ним — архив `.zip` (Windows) или `.tar.gz` (Unix).

Если Dart не в `PATH`:

```bash
python tools/bootstrap_native.py --run --dart "<путь-к-dart>"
python tools/bootstrap_native.py --smoke --dart "<путь-к-dart>"
```

---

## 4. Известный технический долг

Приоритет указан в скобках: P0 — критично, P1 — следующий этап, P2 — позже.

1. **P0 (закрыт 2026-11-26):** `TextBox.measureCore()` считал ширину через число символов. Теперь измерение идёт по метрикам `TextLayout`, добавлено свойство `fontSize`, узкий available width клампится вместо `ArgumentError`.
2. **P1 (закрыт 2026-11-26):** legacy `drawText` переведён на SkParagraph shaping: native `dui_draw_text` строит shaped-параграф через общий `create_paragraph`, шрифт/unicode/font-collection переиспользуются между вызовами, а раскладка кэшируется на окне. Остался только headless-раскладка в тестовом рендерере — там shaping по определению отсутствует.
3. **P2:** Clipboard snapshots охватывают форматы SDL/CF_HTML MIME API, но не произвольные native-only formats вне него. Ручная проверка обмена HTML со сторонними приложениями ещё не выполнена.
4. **P2:** SDL wait ограничен 16 мс, чтобы Dart timers получали управление; это не полностью event-driven async integration. Измеренные 1.53–1.54% idle process CPU и медианная latency около 16.3–16.5 мс пока не оправдывают усложнение backend.
5. **P2:** поиск видимого диапазона и расчёт estimated extent в `VirtualizingStackPanel` линейны по числу items; переменная высота может уточнять позицию на последующих layout pass.
6. **P1 (частично закрыт 2026-11-29):** value layers, DataContext inheritance, styles и темирование реализованы, но универсальное automatic inherited-property propagation и animation engine ещё отсутствуют.
7. **P1 (закрыт 2026-11-26):** единый recursive dispose реализован — `UIElement.dispose()` освобождает поддерево, `onDisposed()` отдаёт контролам их ресурсы, `removeChild()` унифицирует удаление ребёнка, `Window.dispose()` закрывает дерево окна.
8. **P2 (частично закрыт 2026-11-28):** accessibility — реализована backend-independent модель семантики (`SemanticsTree`, role/name/value/state/bounds, синхронизация focus и selection) и мост Windows UI Automation (`native/src/uia_windows.cpp`: поставщик `IRawElementProvider` поверх дерева семантики). Мост отдаёт дерево и состояния, но не выполняет действия: `SetFocus`, `Invoke` кнопки и запись значения поля требуют обратного вызова из native в Dart. macOS NSAccessibility и Linux AT-SPI не сделаны — они требуют чужих машин.
9. **P2 (закрыт 2026-11-26 на Windows x64):** кроссплатформенный CI добавлен (Dart job на трёх ОС и best-effort native job), packaging runtime dependencies и воспроизводимый release build реализованы: `tools/package.py` разбирает зависимости, проверяет, что private-зависимостей нет, собирает бандл с manifest и sha256 и воспроизводимым архивом, а install-правила CMake кладут `icudtl.dat` рядом с библиотекой. Осталось проверить macOS (universal binary, codesign), arm64 и Linux на реальных дистрибутивах. Native job на macOS не запускается: у hosted-runner нет window server, а сборка Skia требует больше диска и времени, чем даёт раннер.
10. **P2 (закрыт 2026-11-26):** SDL video не потокобезопасен, а native-слой не сериализовал обращения к нему — два изолята с окнами роняли процесс. Теперь все SDL-вызовы идут под process-wide рекурсивным мьютексом, host в процессе может быть только один (второй получает явную ошибку), а `SDL_Quit()` не вызывается. Ограничение «один host на процесс» остаётся осознанным: у SDL одна глобальная очередь событий, и поддержка нескольких host потребовала бы её переделки на стороне Dart.

12. **P1 (закрыт 2026-11-28):** направление абзаца в native backend сделано: `DuiTextLayoutOptions` получил поле `direction`, native ставит `SkParagraph::setTextDirection`, native ABI версии 6. Би-алгоритм unicode отдаёт порядок прогонов, а каретка, выделение и попадание мыши считаются по координатам абзаца.

13. **P1:** перенос по словам в headless-раскладке приблизителен: ширина символа считается как 0.6 от кегля, поэтому тестовая раскладка переносит текст не так, как настоящий backend. На native перенос настоящий (SkParagraph), а headless-раскладка нужна только для тестов и тестового рендерера.
13. **P1:** перенос по словам в headless-раскладке приблизителен: ширина символа считается как 0.6 от кегля, поэтому тестовая раскладка переносит текст не так, как настоящий backend. На native перенос настоящий (SkParagraph), а headless-раскладка нужна только для тестов и тестового рендерера. То же касается обрезки: в headless-разкладке точка среза считается по той же ширине символа, поэтому она не совпадает с native.
15. **P1:** мост UI Automation ещё не отдаёт галочку и radio-кнопку: у ролей `checkBox`, `radioButton`, `toggleSwitch`, `slider`, `progressBar`,
`separator` и `link` есть
индекс в дереве семантики и флаг состояния, но мост Windows пока отдачает такие узлы как `UIA_CustomControlTypeId` — нужен `TogglePattern` с состоянием и переключением. Слой 1 без native-работ, поэтому работа остаётся в мостах accessibility.
17. **P1:** при переходе с клавиатуры в группу radio фокус встаёт на первую кнопку, а не на отмеченную: менеджер фокуса не знает про группы. В обычных программах фокус встаёт на отмеченную кнопку группы.
16. **P2:** у `CheckBox` два состояния, как и в плане: третье состояние (неопределённое) для «выбрать всё» ещё не сделано, и в дереве семантики для него есть готовый флаг `indeterminate`.
14. **P1 (закрыт 2026-12-11):** правки `TextArea` отменяются: стек отмены (п. 9 §7.1) сделан, поэтому Ctrl+Z в поле работает, а Ctrl+Shift+Z возвращает правку.
19. **P2 (частично закрыт 2026-12-11):** картинка приходит из памяти или с диска: файл читает окно, а свои ресурсы не поддержаны, поэтому набор картинок надо держать рядом с программой. Иконка — это маленькая картинка, а не глиф иконочного шрифта: векторных иконок и покраски картинки в цвет пока нет. **Частично закрыто 2026-12-11:** тема именованных иконок и набор Phosphor (MIT) сделаны, иконки векторные, их красит тема; свои ресурсы у пакета по-прежнему нет, а пять начертаний набора не вложены.
20. **P2 (частично закрыт 2026-11-29):** векторная графика есть: свой разборщик SVG на Dart без новых зависимостей, картинка рисуется через `drawPath` и остаётся резкой на любом масштабе. Не поддержаны правило заливки even-odd, узоры штриха, текст, градиенты, фильтры и `clipPath`, а прозрачность группы умножается на прозрачность фигур вместо настоящей композиции слоёв.
21. **P3:** своих ресурсов нет: картинки и стили лежат рядом с программой, а набор ресурсов, который собирается в исполняемый файл (как winforms resources или GLib resources), ещё не сделан.
22. **P1 (почти закрыт 2026-12-07):** тема покрывает `Button`, `Label`, `CheckBox`, `Switch`, `RadioButton`, `Slider`, `ProgressBar`, `ScrollBar`, `Separator`, `Border`, `TextBox`, `TextArea`, фон окна и кольцо фокуса. В пакете лежат готовые темы в стиле Mac OS X Jaguar — светлая и тёмная, — но это темы одного стиля: других готовых тем нет, а тема-пакет для чужих тем пока только соглашение (обычный Dart-пакет с экспортированной темой). Теперь тема красит и тело контрола: вид (`ControlLook`) даёт градиент, блик и тень, ореол фокуса вокруг контрола, стрелки полосы прокрутки и пульс кнопки по умолчанию. Отмеченный флажок остаётся белым с синей галочкой, а в Mac OS X он залит акцентным цветом: состояние «отмечен» не входит в состояние контрола, поэтому тема не может им красить. Заливка отмеченного состояния теперь отдельное свойство (`CheckBox.boxCheckedFillColor`, `RadioButton.circleCheckedFillColor`), а тема в стиле Blueprint красит им отмеченный флажок и отмеченную radio-кнопку.
23. **P2:** список в popup-слое не листается: длинный список предметов обрезается краем окна, потому что список в popup не ограничен по высоте и не лежит в `ScrollViewer`. Поле `ComboBox` ищет по набранному тексту через модель фильтра, а не само: своего поля поиска у него нет.
24. **P2:** у меню нет подменю: пункт не может держать другое меню, поэтому вложенное меню и меню с заголовками (п. 49) ждут своей очереди. Меню не листается и не ограничено по высоте, а новая роль меню в дереве семантики пока отдаётся мостом Windows UI Automation как обычный узел.
25. **P2:** дерево не переносит узлы мышью и не рисует линий уровней: узлы стоят в том порядке, в котором их задали, а линии, что ведут к детям, не нарисованы. Дерево не листается и не ограничено по высоте, а в дереве семантики оно стоит как список. Реакция на двойной щелчок и сигналы раскрытия и закрытия узла сделаны 2026-12-02.
18. **P2 (частично закрыт 2026-12-07):** свободное место делят `StackPanel` и `Box`: сетка отдаёт остаток звёздочным дорожкам, а не детям, поэтому `Spacer` в ячейке сетки
    остаётся пустым элементом без смысла. Общее правило для остальных контейнеров ещё не сделано.
11. **P1 (закрыт 2026-11-28):** `TextBox` и `ScrollViewer` шаблоны не поддерживали: шаблон заменял содержимое контрола целиком, а у них содержимое — это текст с выделением и caret либо полосы прокрутки. Теперь у обоих есть модель template parts: контрол отдаёт шаблону именованную часть (`text` у `TextBox`, `content`, `horizontalScrollBar` и `verticalScrollBar` у `ScrollViewer`), а шаблон её размещает; часть, которую шаблон не разместил, остаётся у контрола.
26. **P2 (частично закрыт 2026-12-08):** кадр окна рисует только повреждённую область, но сама растеризация остаётся дорогой: градиент темы в Skia стоит 60–160 нс на пиксель, поэтому большое окно в теме Jaguar всё ещё рисует много пикселей. Кэш растеризованного вида закрыл половину: фигура с градиентом, тенью или ореолом рисуется один раз, а остальные кадры берут её пиксели. Место фигуры больше не входит в ключ кэша, поэтому прокрутка страницы берёт пиксели фигур из кэша, а не рисует их заново: страница темы в стиле Blueprint идёт 60 кадров в секунду вместо 4. Градиент закрыт 2026-12-08: картинка фигуры в кэше держит градиент рядом с фигурой, поэтому контрол с градиентом берёт из кэша ту же картинку, где бы он ни стоял, и тема Aqua идёт 60 кадров в секунду вместо 15. Осталось: кэш не помогает анимации, что меняет вид каждый кадр (пульс кнопки по умолчанию); растеризация остаётся программной (п. 31).
27. **P2 (закрыт 2026-12-12):** native ABI вырос до 14 (`dui_window_set_damage`, `dui_window_read_pixels`, `dui_window_set_cache_enabled`, поле `ellipsize` у `DuiTextLayoutOptions`, состояние клавиш в событиях указателя), поэтому перед публикацией 0.4.0 нужны пересобранные библиотеки для всех платформ — они пересобраны: Windows x64 локально, Linux x64 и macOS arm64 в прогоне CI `48838204624`, все три задачи успешны, все три библиотеки лежат в `build/dist/`. `tool/verify_published.dart` больше не ждёт зашитый номер, а читает `NativeBindings.expectedAbiVersion`.
28. **P2:** правило таблицы стилей CSS не может назвать состояние предка: значения правил ложатся на контролы один раз, а состояние контрола меняется каждый кадр. Поэтому текст отключённой кнопки намерения остаётся белым, а не сереет, как в Blueprint.
29. **P2:** размер контрола остаётся размером набора: кнопка набора выше кнопки Blueprint, потому что её поля заданы в коде контрола, а не темой. Тема красит цвет, форму и тень, но не высоту и не ширину.
30. **P2 (закрыт 2026-12-07):** у темы в стиле Blueprint есть светлая и тёмная: тёмная тема Blueprint 6 получила свою таблицу стилей, а правила тёмной темы считают смешанные цвета вручную, как и светлая.
31. **P2 (частично закрыт 2026-12-20):** GPU backend сделан на Ganesh и Vulkan: окно рисуется на видеокарте, а программный путь остаётся запасным (`DUIX_GPU=0`, потеря устройства, Skia без Vulkan). Кадр 1600×1200 пикселей идёт 16,6 мс по медиане вместо 61 мс на растре. `tools/bootstrap_native.py` собирает Skia с Ganesh на Vulkan и SDL с Vulkan, поэтому CI и дистрибуция получают GPU-путь вместе с библиотекой. Осталось: проверка macOS (MoltenVK) и Linux, потеря устройства и смена монитора, пересборка библиотек всех платформ для дистрибуции. Рядом с этим стоял градиент, и он закрыт 2026-12-08 без правки C ABI: сдвиг градиента к началу фигуры делает native-слой, у него есть и фигура, и её место (п. 26).
32. **P2 (частично закрыт 2026-12-08):** живой ресайз окна стоил 47 мс на шаг, потому что окно красилось дважды: система присылает новый размер окна дважды — размер окна и размер его пикселей, — а оба события красили окно. Native-слой помнит размер последнего живого ресайза и пропускает событие, что повторяет тот же размер, поэтому шаг стоит 27 мс и одно окно рисует один кадр. Осталось: пересоздание поверхности окна на каждом новом размере (2.1 мс) и копирование пикселей в текстуру окна; остаток времени — ожидание вертикальной синхронизации.

33. **P2 (частично закрыт 2026-12-08):** контроллер перетаскивания (`DragController`) сделан, и бегунок полосы прокрутки и ползунок тащат его, а не своими руками. Готовых контроллеров в наборе всё ещё мало: контроллер движения указателя (`MotionController`) и жесты (`GestureController`, `ClickGesture`, `DragGesture`, `SwipeGesture`) сделаны 2026-12-08. У жеста осталось одно ограничение: он узнаёт форму, пока указатель над элементом, — указатель берётся только после распознавания, иначе заморозился бы указатель по всему дереву, а если указатель ушёл из элемента раньше порога, форму узнать уже не удастся. Прямые события (вход и выход указателя) не доходят до контроллеров предков и до контроллера окна — так же, как в GTK, где события входа и выхода не распространяются. Окно не может узнать, что указатель ушёл из окна: SDL3 не сообщает об уходе указателя за окно. Касаний в native-слое нет вовсе.

34. **P2:** текст меняет цвет вместе с темой, и на это уходит пересборка абзаца: SkParagraph помнит цвет своего текстового блоба, поэтому новый цвет требует нового абзаца, а он значит новое shaping текста. Обычно это не мешает — цвет текста меняют смена темы и состояние контрола, — но программа, что меняет цвет текста каждый кадр, будет shaping'ить текст каждый кадр.

35. **P2:** вариант кнопки — это класс CSS, а правило называет один класс, поэтому тема держит правило на каждую пару «намерение + вариант»: у темы в стиле Blueprint четыре намерения и два варианта, и это сорок четыре правила на тему. Дальше по этой дороге — токены намерений, чтобы правило брало цвет из токена, а не писало его руками.
36. **P2:** в GTK режим обрезки — это класс стиля (`.start`, `.middle`, `.end`), а у duix — свойство `ellipsize`: тема может написать правило на любой класс, но самих классов `.start`, `.middle` и `.end` у контролов нет. Обрезка в GTK умеет и несколько строк (`.end` с двумя строками), а у duix текст, что не влезает, становится одной строкой.
37. **P2:** список и дерево не умеют переставлять предметы перетаскиванием: для этого нужен жест перетаскивания на строках и общий протокол переноса между деревьями, а в duix есть только жест, что водит указателем.
38. **P2 (частично закрыт 2026-12-08):** слой тостов показывал один тост за раз, как `AdwToastOverlay` первых версий: теперь тосты стоят стопкой, у тоста есть приоритет, и тост с высоким приоритетом приходит сразу, вытесняя самый старый тост стопки в очередь. Тост не объявляет себя программе чтения с экрана, не берёт свой заголовок и не переносит текст на вторую строку.
39. **P2 (закрыт 2026-12-12):** таблица листается вниз и вбок, в ячейках могут стоять свои виджеты, а выбор многих строк работает и с клавиатуры, и с мыши: `Shift` со стрелками расширяет выбор, `Ctrl+A` выбирает все строки, `Ctrl` с кликом добавляет строку к выбору или отнимает её, а `Shift` с кликом расширяет выбор от последней выбранной строки. Для мыши native-слой отдаёт состояние клавиш в событии указателя, поэтому ABI вырос до 14 и библиотеки всех платформ нужно пересобрать.
40. **P2 (открыт 2026-12-27):** drag-регионы окна живут на самом окне, поэтому последний записавший выигрывает: две шапки в сплит-view не могут владеть перетаскиванием порознь, а окно с несколькими шапками отдаёт перетаскивание той, что перерисовалась последней. Перетаскивание и ресайз за краем в фоне проверить нельзя — нужен foreground, а на машине пользователя он недопустим; косвенно hit-test подтверждён системой (WM_NCHITTEST назвал точку в шапке caption'ом). macOS и Linux не проверены: hit-test в SDL 3.2 поддержан на Windows, macOS, Wayland и X11, но нужены чужие машины.

---

## 5. Правила выполнения работ

- Выполнять один небольшой вертикальный шаг за рабочую сессию.
- После каждого шага оставлять проект компилируемым.
- После изменения C ABI обновлять одновременно header, C++, Dart typedef, lookup и вызов.
- После изменения C ABI обязательно пересобирать native library.
- Не добавлять новую функциональность без минимального теста или smoke-примера.
- Не смешивать рефакторинг property system с добавлением новых контролов.
- Не оптимизировать rendering до появления корректного текста и ввода.
- GPU backend — это Ganesh на Vulkan; программный путь остаётся запасным и проверяется вместе с GPU.
- В конце сессии обновлять разделы «Текущее состояние», «Ближайшие задачи» и «Журнал работ».

---

# Этап 0. Стабилизация и диагностика

Цель: обеспечить быстрый feedback loop перед усложнением текста.

## 0.1. Добавить native smoke-режим

- [x] Добавить флаг `--smoke` или отдельный `example/native_smoke.dart`.
- [x] Открыть окно, нарисовать несколько кадров и автоматически закрыть его.
- [x] Проверить создание и уничтожение host/window без утечек и падений.
- [x] Возвращать ненулевой exit code при native error.
- [x] Не запускать бесконечный event loop в автоматическом smoke-тесте.

Критерий готовности: одна команда запускает native backend и завершается без ручного закрытия окна.

**Проверено пользователем:** `Native smoke passed: 3 frames rendered.`

## 0.2. Добавить диагностические метрики

- [x] Показывать `displayScale`, `pixelDensity`, logical size и physical size.
- [x] Добавить счётчик `renderFrame` и число фактических present.
- [x] Сделать диагностику отключаемой.
- [x] Не печатать сообщения каждый кадр.

Критерий готовности: можно однозначно определить текущие размеры, масштаб и частоту рендеринга.

## 0.3. Добавить базовые ABI-тесты

- [x] Проверить `dui_abi_version()`.
- [x] Проверить создание/уничтожение host.
- [x] Проверить ошибки при нулевых указателях.
- [x] Документировать потоки, на которых разрешено вызывать функции.

Критерий готовности: базовый C ABI проверяется отдельно от UI-контролов.

---

# Этап 1. Нативная текстовая раскладка

Цель: единый источник истины для measurement и drawing текста.

## 1.1. Спроектировать `TextLayout`

Предлагаемый Dart API:

```dart
abstract interface class TextLayout {
  double get width;
  double get height;
  double get baseline;

  void draw(DrawingContext context, Point position);
  TextPosition hitTest(Point position);
  Rect caretRect(int offset);
  List<Rect> selectionRects(int start, int end);
  void dispose();
}
```

Требования:

- [x] `Label` не рассчитывает ширину по числу символов.
- [x] Текстовая раскладка кэшируется.
- [x] Cache invalidation происходит при изменении text, font, fontSize, width и scale.
- [x] `TextLayout` не становится публичной Skia-сущностью.
- [x] Время жизни native handles определено явно.

Зафиксированный контракт:

- `TextLayoutFactory.create()` возвращает объект с одним явным владельцем.
- Владелец вызывает `dispose()` при замене layout и при окончательном уничтожении контрола или cache entry.
- `dispose()` идемпотентен; остальные операции после него выбрасывают `StateError`.
- Native handle скрыт внутри backend-реализации и не входит в публичный контракт.
- `TextPosition.offset`, `caretRect()` и `selectionRects()` используют UTF-16 code unit offsets.
- Cache key — `TextLayoutOptions`: text, fontFamily, fontSize, maxWidth, scale и alignment.

## 1.2. Расширить Skia-сборку

- [x] Включить SkParagraph.
- [x] Включить необходимые HarfBuzz/ICU зависимости.
- [x] Обновить GN args в bootstrap.
- [ ] Проверить Linux fontconfig/Freetype.
- [x] Проверить Windows system font manager.
- [ ] Проверить macOS CoreText.
- [x] Зафиксировать получившиеся linker dependencies в CMake.

Критерий готовности: одинаковый текст строится и измеряется через SkParagraph на трёх ОС. На Windows критерий выполнен. Для Linux и macOS добавлены platform-specific font manager/scanner, но реальные сборка и Paragraph smoke на этих ОС ещё не запускались, поэтому общий критерий готовности не подтверждён.

## 1.3. Добавить native text handles в C ABI

Ориентировочные операции:

```text
text_layout_create
text_layout_destroy
text_layout_measure
text_layout_draw
text_layout_hit_test
text_layout_caret_rect
text_layout_selection_rects
```

Требования:

- [x] Использовать opaque `DuiTextLayout*`.
- [x] Передавать UTF-8 и явную длину.
- [x] Не возвращать указатели на временные C++-строки.
- [x] Возвращать простые структуры с `struct_size`.
- [x] Обрабатывать ошибки без C++ exceptions за ABI boundary.

## 1.4. Перевести `Label` на `TextLayout`

- [x] Получить реальные `width`, `height` и baseline.
- [x] Учитывать доступную ширину в `measureCore()`.
- [ ] Добавить `maxLines`, overflow и wrapping позже отдельными свойствами.
- [x] Не пересоздавать layout, если параметры не изменились.
- [x] Реализовать headless text layout для unit-тестов.

Критерий готовности: measurement совпадает с фактически нарисованным текстом, включая кириллицу и смешанный текст. Выполнено и проверено на Windows; `maxLines` и overflow намеренно оставлены отдельной задачей.

## 1.5. Тестирование текста

- [x] ASCII.
- [x] Кириллица.
- [x] Emoji.
- [x] CJK.
- [x] Arabic/Hebrew.
- [x] Многострочный текст.
- [x] Пустая строка.
- [x] Очень длинная строка.
- [x] Масштабы 1.0, 1.25, 1.5 и 2.0.

Критерий готовности: нет clipping, неправильной ширины и скачков высоты при HiDPI. Автоматические metrics/geometry-проверки и gallery smoke выполнены на Windows. Ручной визуальный контроль clipping на мониторах с разными масштабами ещё не выполнен; Linux и macOS не проверены.

---

# Этап 2. Полноценный TextBox

Цель: базовый однострочный редактор с корректным Unicode/IME поведением.

## 2.1. Модель текста и выделения

- [x] Хранить текст независимо от render layout.
- [x] Ввести selection anchor и active end.
- [x] Определить cursor offset в Unicode code points или UTF-16 offsets и не смешивать модели.
- [x] Добавить команды редактирования вместо обработки клавиш прямо в render logic.
- [x] Проверять диапазоны offsets.

Зафиксировано: `TextSelection.baseOffset` и `extentOffset` — UTF-16 code unit offsets. Backspace/Delete удаляют surrogate pair целиком; полноценная grapheme-cluster навигация пока не реализована.

## 2.2. SDL text input lifecycle

- [x] При получении focus вызвать `SDL_StartTextInput()`.
- [x] Передавать text input area и cursor position.
- [x] При потере focus вызвать `SDL_StopTextInput()`.
- [x] При перемещении/изменении caret обновлять SDL text input area.
- [x] Обрабатывать close/unmount без оставления активного IME.

Проверено на Windows через C ABI и высокоуровневый `TextBox`/`SdlSkiaHost` integration test. Ручная проверка системных IME на Linux/macOS не выполнялась.

## 2.3. Команды редактирования

- [x] Вставка текста.
- [x] Backspace/Delete.
- [x] Left/Right.
- [x] Home/End.
- [x] Ctrl/Cmd+Left/Right.
- [x] Selection с Shift.
- [x] Select All.
- [x] Cut/Copy/Paste.
- [x] Отмена selection при обычном перемещении.

Важно: не формировать вводимый Unicode-текст из key-down событий. Key events нужны для команд, `SDL_EVENT_TEXT_INPUT` — для вставки текста.

Проверено unit/integration-тестами на Windows, включая реальный SDL clipboard. Ручная проверка физической клавиатуры и системных IME не выполнялась; навигация работает по code points и упрощённым word runs, не по grapheme clusters.

## 2.4. IME

- [x] Обрабатывать `SDL_EVENT_TEXT_EDITING`.
- [x] Хранить composition text и composition range.
- [x] Рисовать composition отдельно от подтверждённого текста.
- [x] Не отправлять промежуточный composition как окончательный two-way binding update без явного решения.
- [ ] Проверить русский, китайский/японский ввод и emoji.

Реализация и автоматические события проверены на Windows, включая UTF-16 range для CJK/emoji и ввод кириллицы без composition selection. Последний пункт остаётся открытым для ручной проверки реальных системных IME; автоматические события её не заменяют.

## 2.5. Mouse interaction

- [x] Hit test позиции текста через `TextLayout`.
- [x] Установка caret кликом.
- [x] Selection перетаскиванием.
- [x] Pointer capture во время drag.
- [ ] Двойной клик — выделение слова, если не осложняет этап.

Критерий готовности: можно ввести, выделить, изменить и вставить текст; two-way binding остаётся синхронизированным. Выполнено и проверено unit-тестами и native smoke на Windows. Двойной клик отложен как необязательная часть этапа. Обычные selection/caret и clipping добавлены последующим исправлением отрисовки. Неверные native caret coordinates и UTF-16 selection ranges исправлены, покрыты координатной регрессией и подтверждены ручной проверкой. Граничная навигация также подтверждена вручную; горизонтальная прокрутка пока проверена автоматическими render/mouse/keyboard/native smoke-тестами.

---

# Этап 3. Focus и клавиатурная навигация

## 3.1. FocusManager

- [x] Вынести focus из `Window` в отдельный `FocusManager`.
- [x] Отслеживать focused element и его mount state.
- [x] При unmount focused element корректно очищать или восстанавливать focus.
- [x] Запрещать focus невидимым и disabled контролам.

`FocusManager` проверяет mount state, принадлежность окну, `isFocusable`, а также видимость и доступность всей цепочки родителей. При unmount, disable или hide focus очищается без неявного восстановления; после remount требуется явный `focus()`. Очистка при unmount корректно завершает SDL text input.

## 3.2. Tab traversal

- [x] Построить порядок обхода по logical tree.
- [x] Реализовать Tab и Shift+Tab.
- [x] Добавить `focusable`, `tabIndex` только при необходимости.
- [x] Реализовать focus scope для будущих dialogs/popups.

Обход выполняется в прямом порядке logical tree с wrap-around и пропускает non-focusable, disabled и невидимые ветви. Используется существующий `Control.isFocusable`; `tabIndex` не добавлен за ненадобностью. `UIElement.isFocusScope` ограничивает обход потомками ближайшей области focused control; вложенные scope имеют приоритет. Обработанный routed `keyDown` отменяет автоматический переход, Ctrl/Cmd+Tab его не запускают.

## 3.3. Keyboard activation

- [x] Button активируется Space/Enter.
- [x] Key events имеют modifiers и physical/logical key.
- [x] Обработанное событие не вызывает повторную активацию родителя.

Критерий готовности: пример можно полностью использовать без мыши. Выполнено для текущих примеров: Tab/Shift+Tab выбирают контролы, Space/Enter активируют focused Button, TextBox сохраняет клавиатурное редактирование. Проверено автоматически и native smoke; физическая клавиатура вручную не проверялась.

---

# Этап 4. Frame scheduling и производительность

## 4.1. Убрать постоянный рендеринг

- [x] Рисовать только при `frameScheduled` или необходимости animation tick.
- [x] Не вызывать present, если кадр не изменился.
- [x] Сохранить обработку событий даже без повреждённого кадра.
- [x] Включить SDL VSync.
- [x] Убрать постоянную задержку 8 мс как основной scheduling mechanism.

## 4.2. Централизовать scheduler

- [x] Объединять несколько invalidate в один кадр.
- [x] Отделять layout pass от paint pass.
- [x] Не допускать рекурсивного запуска layout во время layout.
- [x] Добавить diagnostics: scheduled/layout/painted/presented.

## 4.3. Кэширование

- [x] Кэшировать `TextLayout`.
- [x] Кэшировать paths/paints, если профилирование покажет необходимость — замеры не выявили необходимости, новый cache не добавлен.
- [x] Не вводить retained GPU scene graph на CPU backend.
- [x] Добавить damage rectangles только после профилирования — профилирование выполнено, damage rectangles не добавлены.

Критерий готовности достигнут на Windows benchmark: idle process CPU 1.53–1.54%, нулевой прирост кадров в idle, 60 async updates дают 60 кадров с медианной latency около 16.3–16.5 мс. Это локальный замер, а не кроссплатформенная гарантия.

---

# Этап 5. Layout system

## 5.1. Уточнить constraints

- [x] Добавить min/max width/height.
- [x] Добавить margin как attached/layout property.
- [x] Добавить horizontal/vertical alignment.
- [x] Различить desired size, arranged size и actual bounds.
- [x] Проверить поведение при infinite constraints.

`desiredSize` включает margin, `arrangedSize` описывает выделенный слот, а `bounds` — фактический прямоугольник контрола после вычитания margin и выравнивания. Stretch остаётся режимом по умолчанию; min/max проверяются при установке, min может превышать доступный размер, но фактические bounds остаются внутри слота. Measure cache учитывает новые available constraints. `StackPanel` передаёт детям бесконечность по главной оси; headless и native text layouts сохраняют конечные metrics при бесконечной ширине.

Растяжение разведено по осям, как `hexpand` и `vexpand` в GTK: у элемента есть `expandsHorizontally` и `expandsVertically`, а `isExpanding` — сокращение «обе оси». Панель даёт свободное место только детям, которые просят о нём вдоль её оси, поэтому ребёнок может попросить о ширине, не прося о высоте.

## 5.2. DockPanel

- [x] Добавить `Dock` attached property.
- [x] Реализовать последовательное распределение пространства.
- [x] Добавить last-child-fill.

`DockPanel.dockProperty` использует существующий `DuiProperty<UIElement, Dock>`; `getDock()`/`setDock()` работают с любым `UIElement`, а изменение значения инвалидирует measure родителя. Дети последовательно занимают left/top/right/bottom в remaining rect. `lastChildFill` по умолчанию включён и применяется к последнему видимому ребёнку; при исчерпании пространства slots ограничиваются нулём. Margin, alignment, infinite constraints, изменение `Dock`/`lastChildFill` и скрытые дети покрыты координатными тестами.

## 5.3. Grid

- [x] Auto, Pixel и Star tracks.
- [x] Row/column definitions.
- [x] Gap.
- [x] RowSpan/ColumnSpan после базовой версии.
- [x] Тесты на дробные размеры и HiDPI rounding.

Версия использует `GridLength.auto`, `GridLength.pixel()` и `GridLength.star(weight)`, наблюдаемые `RowDefinition`/`ColumnDefinition` и `rowSpacing`/`columnSpacing`. Attached `Grid.row`/`Grid.column` по умолчанию равны 0, а `rowSpan`/`columnSpan` — 1; пустые definitions создают по одному Star track. Auto учитывает максимальный desired size ячейки, Pixel фиксирует размер, Star делит остаток по весам. Spanning-children измеряются по объединённым tracks и промежуточным gaps: дефицит равномерно распределяется между Auto-tracks диапазона, а при бесконечном constraint без Auto — между Star-tracks. После роста Auto конечные Star-доли пересчитываются. Auto-строки повторно измеряются после определения ширины столбцов, а arrange объединяет уже HiDPI-округлённые границы первого и последнего track, включая промежуточные gaps.

## 5.4. ScrollViewer

- [x] Viewport и content extent.
- [x] Mouse wheel.
- [x] Scrollbars.
- [x] Clip при render и hit test.
- [x] Keyboard scrolling после focus scopes.

`ScrollViewer` измеряет content с бесконечным constraint по каждой разрешённой оси и повторно разрешает Auto scrollbars с учётом их перекрёстного влияния на viewport. Поддерживаются `horizontalOffset`/`verticalOffset`, `scrollTo()`, `scrollBy()`, `scrollToStart()`/`scrollToEnd()`, четыре режима `ScrollBarVisibility` и пропорциональные thumbs с минимальным размером. Mouse wheel и клавиши arrows/PageUp/PageDown/Home/End проходят routed events от focused descendants. Scrollbar track выполняет page scrolling, thumb использует pointer capture. Content ограничен viewport и при render, и при hit test.

Критерий готовности этапа 5 выполнен: `example/native_scroll_viewer.dart` собирает типовое окно настроек без абсолютного позиционирования. Корневой `DockPanel` размещает header, footer и заполняющий `ScrollViewer`; каждая секция использует `DockPanel` и двухколоночный Auto/Star `Grid` с Label/TextBox. Пример поддерживает `--smoke --diagnostics`; smoke проверяет регионы layout, wheel, PageDown из focused TextBox и активацию footer Button. Для margin добавлен стандартный `EdgeInsets.only()`.

---

# Этап 6. Коллекции и ItemsControl

## 6.1. ObservableCollection

- [x] Add/remove/insert/move/reset notifications.
- [x] Строгая модель подписки и disposal.
- [x] Не пересоздавать всё дерево при точечном изменении.

`ObservableCollection<T>` реализует `ListBase<T>`, отдельные `add`/`insert`/`remove`/`replace`/`move`/`reset`-события с индексами и неизменяемыми списками элементов, snapshot dispatch listeners, отменяемые подписки и идемпотентный `dispose()`. После disposal мутации и новые подписки запрещены.

## 6.2. ItemsControl

- [x] Items source.
- [x] Item template как factory, не как rebuild существующего контрола.
- [x] Переиспользование контейнеров по ключу при перемещении.
- [x] Корректный unmount/dispose удалённых элементов.

`ItemTemplate<T>` вызывается только для материализуемого item; `dataContext` хранит сам item. Ключи должны быть уникальны. Add/insert/remove/replace не пересоздают unaffected siblings, move/reset сохраняют identity по ключу. Удалённый элемент отсоединяется и unmount, включая очистку focus; смена source отменяет старую подписку.

## 6.3. VirtualizingStackPanel

- [x] Создавать только видимые элементы плюс небольшой buffer.
- [x] Поддерживать estimated extent.
- [x] Обрабатывать переменную высоту элементов.
- [x] Проверять focus и selection при recycling.

Виртуализация использует `verticalOffset`/`viewportHeight` непосредственного родителя `ScrollViewer`; создаются видимые элементы и buffer, measured heights уточняют estimated extent. Повторная прокрутка сохраняет overlapping keyed elements, recycling очищает focus и не переносит selection state в новый контейнер. Поиск offset и extent пока линейны по числу items; сложных иерархических контейнеров и pooling отдельных контролов нет.

Критерий готовности выполнен: native smoke прокручивает список из 100 000 простых элементов к середине и концу, в конечном viewport создано 16 контейнеров вместо 100 000, затем отрисованы 3 кадра. Unit-тест проверяет extent 2 400 000 и менее 50 контейнеров.

---

# Этап 7. Property system, стили и шаблоны

## 7.1. Жизненный цикл bindings

- [x] Определить поведение `cancel()`: отсоединение, сохранение последнего значения или возврат к local value.
- [x] Отменять bindings при dispose.
- [x] Предотвращать повторное уведомление при двустороннем обновлении.
- [x] Добавить binding diagnostics и понятные ошибки.

`cancel()` отписывает listener и сохраняет последнее синхронизированное значение в local value только если над binding нет явного local; повторный cancel безопасен. Замена binding отменяет прежний, а ошибка initial read нового источника не разрушает прежнюю привязку. `PropertyOwner.dispose()` отменяет все bindings и запрещает последующие `bind()`/`setValue()`, но оставляет чтение сохранённых значений доступным. `ItemsControl.dispose()` вызывает базовый dispose.

Two-way write подавляет reentrant source callback, затем выполняет одну синхронизацию и одно property notification; это работает и для `CallbackBinding`, который не уведомляет из write. `BindingSubscription` предоставляет `property`, `mode`, `isCancelled` и диагностический `toString()`. `BindingException` содержит property, operation (`Initial read`/`Read`/`Write`/subscription) и исходную cause.

## 7.2. Приоритеты значений

```text
default < inherited < style < binding < local < animation
```

Реализованы `DuiValueSource`, `getValueSource()`, отдельные `setInheritedValue()`/`setStyleValue()`/`setAnimationValue()` и соответствующие clear API. Nullable values различаются по наличию записи в слое. Уведомления публикуются только при изменении effective value; скрытые изменения источника не создают ложных property changes.

One-way local маскирует binding, но не отменяет его; `clearLocalValue()` восстанавливает актуальное binding value. Новый `bind()` удаляет прежний явный local, поэтому становится effective value. `cancel()` сохраняет последнее binding value как local только при отсутствии явного local поверх него. Two-way setter продолжает писать в источник даже под animation mask. Присваивание default без активного binding не создаёт явный local, поэтому constructor defaults контролов не блокируют style/inherited.

На этом шаге реализованы ручные value layers, а не универсальное automatic inherited-property propagation, styles/control templates или animation engine. Automatic propagation для `DataContext` добавлено отдельно в этапе 7.3.

## 7.3. DataContext

- [x] Наследование по logical tree.
- [x] Типобезопасные accessors.
- [x] Строковые paths, `dart:mirrors` и кодогенерация не используются.

`UIElement.dataContextProperty` использует общие value layers. При attach/detach и изменении effective context предка inherited layer рекурсивно обновляется у descendants; local, style, binding и animation продолжают действовать по общим приоритетам. `effectiveDataContext` сохранён как compatibility alias.

`dataContextAs<T>()` возвращает типизированное значение или null, `requireDataContext<T>()` возвращает значение либо выбрасывает `StateError`. `ItemsControl` задаёт item как local context корня шаблона, поэтому item перекрывает ancestor context и наследуется вложенными контролами.

## 7.4. Styles и templates

- [x] Named style или type style.
- [x] Setter-ы свойств.
- [x] Control template как persistent subtree factory.
- [x] Template bindings без потери идентичности после смены обычных свойств.

`Style<TOwner>` содержит типизированные `DuiSetter<TOwner, T>` и необязательное имя, применяется через `UIElement.styleProperty`. Setters записываются в style layer; local/binding/animation сохраняют приоритет. При замене style общие свойства обновляются без промежуточного clear, отсутствующие в новом style setters удаляются. Несовместимый owner type отклоняется.

`ControlTemplate<Button>` создаёт subtree один раз; `ContentPresenter` переносит текущий content в шаблон и следит за его заменой. `PropertyBinding` и `MappedBinding` связывают элементы шаблона с typed properties, включая `Button.isPressedProperty`, без строковых paths. Обычные property/content changes не вызывают factory повторно. При замене template старое subtree отсоединяется и его property bindings освобождаются; content сохраняет identity и возвращается под Button.

Шаблоны распространены на любой контрол: механика живёт в `TemplatedControl`, а `ContentControl` — её подкласс. Контрол без template-свойства шаблон не поддерживает (`template` всегда null, установка бросает `StateError`). Тип шаблона остаётся типизированным на конкретном контроле (`ControlTemplate<Button>`), база хранит `ControlTemplate<dynamic>?` и делает явный downcast в конкретном классе. Собственный контент виджета вынесен в `measureContentCore`/`arrangeContentCore`/`renderContentCore`/`hitTestContentCore`: при наличии шаблона база мержит, раскладывает, рисует и hit-тестит поддерево шаблона, а иначе — собственный контент. Focus ring рисует база (после контента, сверху), поэтому виджету не нужно рисовать его самому.

Критерий готовности выполнен: custom Border заменяет default Button background, pointer/keyboard activation и focus ring сохраняются. Шаблоны работают не только для Button: template задаётся любому контролу через его собственное template-свойство.

---

# Этап 8. Production readiness

## 8.1. Accessibility

- [x] Добавить semantics к дереву: role, name, value, state, bounds.
- [x] Windows UI Automation.
- [ ] macOS NSAccessibility.
- [ ] Linux AT-SPI.
- [x] Синхронизировать focus и selection.

Семантика backend-independent: `SemanticsTree` строится по требованию из дерева
контролов и снимает role, name, value, state, bounds и выделение текста. Фокус и
выделение читаются в момент построения, поэтому снимок всегда актуален. Элементы
без роли сворачиваются, контрол забирает имя label-контента.

Мост Windows UI Automation реализован в native-слое: окно отдаёт корень фрагмента
(`IRawElementProviderFragmentRoot`), а тот — дерево виджетов как элементы
`IRawElementProviderSimple` с типом управления, именем, значением, границами на
экране и состоянием. Остались macOS NSAccessibility и Linux AT-SPI: их нельзя
собрать и проверить на этой машине.

## 8.2. Нативная интеграция

- [ ] Clipboard с форматами.
  - [x] Универсальный MIME C ABI/Dart FFI: multi-format write, has/read, binary и empty payloads.
  - [x] Windows `text/html` через CF_HTML: UTF-8 offsets, fragment read/write и совместимость с остальными MIME-форматами.
  - [x] Высокоуровневый backend-independent formatted clipboard API через `Window`/`WindowHost`, `ClipboardHandler` и MIME-константы.
  - [x] Перечисление MIME-форматов, очистка clipboard и полный snapshot/restore в integration cleanup.
  - [ ] Ручная проверка HTML в сторонних приложениях.
- [ ] File dialogs.
  - [x] Standalone `FileDialog.showOpen([parent])` с настройками в свойствах title/initialDirectory/filters и `null` при отмене; compatibility API через `Window` сохранён.
  - [x] Windows `IFileOpenDialog` с родительским HWND либо без owner, UTF-8 path и явным освобождением native string.
  - [x] Headless contract-тесты и `example/native_open_file_dialog.dart`.
  - [x] Typed filters (`txt`/`*.txt` и `*` для всех файлов) и initial directory через Windows `SetFileTypes`/`SetFolder`.
  - [x] Пользователь подтвердил parent/ownerless и filters/initialDirectory на Windows.
  - [x] Linux `GtkFileDialog`: title, initial directory, filters и ownerless fallback; SDL X11/Wayland handles не преобразуются в `GtkWindow*`.
  - [x] macOS `NSOpenPanel`: title, initial directory, объединённые UTType filters, `*` для всех файлов и sheet для SDL `NSWindow`.
  - [ ] Собрать и вручную проверить Linux `GtkFileDialog` на X11/Wayland и macOS `NSOpenPanel`. Собственные самодельные диалоги не использовать.
- [ ] Native menus.
- [ ] Drag-and-drop.
- [ ] Notifications/tray по необходимости.

## 8.3. Packaging

- [x] Разбор runtime-зависимостей `dui_native`: PE import table на Windows, `ldd` на
  Linux, `otool -L` на macOS; зависимость считается private, если её не providing
  система — она обязана лежать рядом с библиотекой.
- [x] Windows: runtime DLL проверены на x64 (11 зависимостей, все системные).
  Архитектура arm64 ещё не собрана.
- [ ] macOS: dylib rpath задан (`@executable_path;@loader_path;@executable_path/../Frameworks`,
  install name `@rpath`), но universal binary и codesign/notarization не сделаны.
- [ ] Linux: rpath `$ORIGIN` задан, зависимости классифицируются по `ldd`, но сборка
  и проверка на реальном дистрибутиве не выполнялись.
- [x] Воспроизводимый release build: `tools/package.py` собирает бандл с
  `manifest.json` и sha256, архив с фиксированными timestamps даёт одинаковый
  sha256 при повторных прогонах.
- [x] Install-правила CMake: библиотека в `bin/` (Windows) или `lib/` (Unix),
  `icudtl.dat` рядом с библиотекой только на Windows (на Unix Skia вшивает данные
  ICU в библиотеку), относительный rpath.
- [ ] Проверка зависимостей на чистой машине — не выполнена, есть только
  автоматическая проверка состава импортов.

## 8.4. CI и тестирование

- [x] Dart analyze/test на Windows, macOS и Linux.
- [x] Native build на всех ОС (Windows, Linux, macOS arm64) — библиотеки
  выгружаются артефактами и собраны в опубликованный пакет.
- [x] Smoke window test (Windows и Linux; на macOS runner нет window server).
- [ ] Layout golden tests.
- [ ] Text golden tests при разных displayScale.
- [ ] Ввод и focus integration tests.
- [ ] Проверка native memory ownership.

---

## 6. Матрица ручного тестирования

Для каждого крупного этапа проверять:

| Область | Проверки |
|---|---|
| Windows | 100%, 125%, 150%, 200%, два монитора с разным scale |
| macOS | Retina/non-Retina, перемещение окна между дисплеями |
| Linux | X11 и Wayland, fractional scaling |
| Text | ASCII, кириллица, CJK, emoji, RTL |
| Input | mouse, wheel, keyboard, IME, clipboard |
| Lifecycle | remove focused element, close window, reopen, dispose |
| Performance | idle CPU, resize, long list, continuous text input |

---

## 7. Ближайшие задачи

Порядок ближайших рабочих сессий:

Пункты 1, 2, 4, 6, 7, 8, 9, 10, 11, 13, 67 требуют macOS/Linux, сторонних приложений
или живого IME и выполняются пользователем; пункт 3 доступен для кодовой
работы на текущей машине.

1. **Ручная проверка этапа 8.2:** на macOS собрать Objective‑C++ backend и проверить `NSOpenPanel` в parent/ownerless-режимах, title/initialDirectory/filters и Unicode paths; на Linux аналогично проверить GTK 4.10+ на X11/Wayland (parent пока ownerless).
2. **Ручная проверка clipboard:** проверить вставку CF_HTML в Word, браузер и другие сторонние приложения.
3. **Этап 8.1, мосты:** модель семантики готова; мост Windows UI Automation сделан и проверен на этой машине (дерево, свойства, состояния, события фокуса). Остались macOS NSAccessibility и Linux AT-SPI — они требуют чужих машин. Открытый вопрос моста: действия (`SetFocus`, `Invoke` кнопки, запись значения поля) требуют обратного вызова из native в Dart.
4. **Ручная проверка ScrollViewer:** автоматическая часть закрыта полностью — `example/native_scroll_viewer.dart --smoke` проходит на Windows (wheel, drag ползунка, клик по треку, клавиатура, offsets, bounds, 3 кадра, scale 2.0); остаётся только визуальная проверка clipping и resize при разных display scales.
5. **Автоматизация ScrollViewer (закрыт 2026-11-26):** thumb dragging, клик по треку и клавиатурная прокрутка закрыты в native-тесте `test/native_scroll_viewer_test.dart` и в smoke-режиме примера — через публичные `dispatchPointerDown/Move/Up` и `dispatchKeyDown`.
6. **Незавершённая часть этапа 1.2 (закрыт 2026-11-27):** сборка и Paragraph smoke проверены на Linux (FontConfig/Freetype) и macOS (CoreText) — CI собирает библиотеку и запускает `dui_paragraph_smoke` на обоих runner'ах, шаг падал бы при ошибке. Живая проверка текста на этих платформах остаётся в пунктах 7 и 8.
7. **Ручная визуальная проверка:** открыть text gallery и TextBox на мониторах с разными масштабами, проверить clipping, selection и caret; отдельно посмотреть FPS-overlay в `--diagnostics` — после перевода на SkParagraph текст в нём стал shaped, baseline сдвинут на `y + font_size`, как и раньше.
8. **Ручная проверка этапа 2.4:** русский, китайский/японский ввод и emoji через реальные системные IME.
9. **Ручная проверка lifecycle:** dispose поддерева, повторное открытие окна после `close()`, поведение `Window.dispose()`.
10. **Этап 8.3, остаток — нужны другие машины:** macOS x64 (universal binary x64+arm64) и codesign/notarization, проверка dylib rpath в собранном приложении; Linux arm64 — сборка на arm64-машине и проверка rpath `$ORIGIN` вместе с зависимостями; Windows arm64 — сборка и проверка, что arm64-библиотека тоже ставится install-правилами. macOS arm64 и Linux x64 собраны через CI (2026-11-27) и лежат в пакете.
11. **Этап 8.3, чистая машина:** развернуть бандл из `build/release/` на машине без Skia, SDL и ICU. Сейчас состав импортов DLL проверяется автоматически, но запуск на «голой» системе не выполнялся.
12. **Потокобезопасность native-слоя (закрыт 2026-11-26):** SDL-вызовы сериализованы process-wide мьютексом, host в процессе может быть только один, `SDL_Quit()` не вызывается; поведение закреплено тремя native-тестами с двумя изолятами. Дальше по этой теме можно думать только про несколько host — для этого нужна переделка глобальной очереди событий SDL.
13. **Публикация пакета на pub.dev (закрыт 2026-11-27):** пакет `duix` 0.1.0 опубликован — https://pub.dev/packages/duix. Внутри: лицензия MIT с файлом `LICENSE`, поля `homepage`/`repository`, description и topics, сборки нативной библиотеки для Windows x64, macOS arm64 и Linux x64, разложенные в `build/dist/<платформа>-<архитектура>/`, и дистрибуция `python tools/package.py --dist` в `../duix-publish`. Осталось: macOS x64, Linux arm64 и Windows arm64, codesign/notarization для macOS и публикация следующих версий. Пакет вырос до 0.2.0 (2026-11-30): темирование, готовые темы Aqua, окно без мигания при запуске и документация по расширению набора.
14. **Публикация 0.3.0 (закрыт 2026-12-09):** native ABI вырос до 12, поэтому нужны пересобранные библиотеки для всех платформ — они собраны: Windows x64 локально, Linux x64 и macOS arm64 в прогоне CI `48308627267`, все три задачи успешны, все три библиотеки лежат в `build/dist/`. Версия 0.3.0 опубликована на pub.dev: там теперь 0.1.0, 0.2.0 и 0.3.0. В опубликованном пакете сплит-видов нет — они сделаны позже, поэтому идут в 0.4.0.
15. **Тёмная тема в стиле Blueprint (закрыт 2026-12-07):** `blueprintDarkTheme` красит набор так, как красит Blueprint 6 в тёмном режиме, а `blueprintTheme(isDark: ...)` выбирает тему по режиму.
16. **Кэш растеризованного вида и прокрутка (закрыт 2026-12-08):** место фигуры больше не входит в ключ кэша, поэтому прокрутка страницы берёт пиксели фигур из кэша, а не рисует их заново: страница темы в стиле Blueprint идёт 60 кадров в секунду вместо 4. Замер — `example/native_scroll_benchmark.dart`, ключ кэша и его правила — п. 26 и п. 31 §4.
18. **Градиент в кэше растеризованного вида (закрыт 2026-12-08):** картинка фигуры с градиентом в кэше держит градиент рядом с фигурой, поэтому контрол с градиентом берёт из кэша ту же картинку, где бы он ни стоял: тема Aqua идёт 60 кадров в секунду вместо 15 (64.7 → 16.5 мс на кадр прокрутки). Замер — `example/native_scroll_benchmark.dart --aqua`, долг — п. 26 §4.
17. **Живой ресайз окна (закрыт 2026-12-08):** окно красится один раз на шаг ресайза, а не дважды — система присылает новый размер окна дважды, и native-слой пропускает событие, что повторяет тот же размер. Шаг ресайза стоит 27 мс вместо 47 мс. Замер — `example/native_resize_benchmark.dart`, замер native-слоя — `tool/native_benchmark.dart`, долг — п. 32 §4.
19. **Контроллеры событий (закрыт 2026-12-08):** контроллер (`EventController`) прикрепляется к элементу или к окну и говорит, в какой фазе распространения события он хочет его слышать: `capture` (до цели), `target` (только цель) или `bubble` (после цели). Свои обработчики элемента слышат событие раньше его контроллеров, а контроллер окна слышит события дерева и попапов. Дальше по этой дороге — готовые контроллеры и жесты: контроллер перетаскивания (п. 20), контроллер движения указателя (п. 21) и жесты (п. 22).
21. **Контроллер движения указателя (закрыт 2026-12-08):** `MotionController` говорит, когда указатель пришёл над элементом и когда ушёл, и насколько прошёл. Указатель приходит над любым элементом, а не только над контролом: окно считает путь указателя до корня дерева, и каждый элемент пути получает своё событие входа и выхода.
20. **Контроллер перетаскивания (закрыт 2026-12-08):** `DragController` берёт указатель на время жеста, поэтому движение и отпускание приходят к элементу, даже если указатель ушёл из его границ; жест говорит о начале, движении, конце и отмене. Полоса прокрутки и ползунок переписаны на него — жест написан один раз.
22. **Жесты GTK (закрыт 2026-12-08):** `GestureController` — база жеста: он следит за нажатием, узнаёт форму (щелчок, перетаскивание, свайп), забирает последовательность указателя и говорит о себе фазами `begin`, `update`, `end` и `cancel`. `GestureGroup` — группа жестов, которые соревнуются за указатель: кто первым узнал форму, забирает последовательность, а остальные отменяются. Готовые жесты: `ClickGesture` (щелчок), `DragGesture` (перетаскивание) и `SwipeGesture` (свайп). Дальше по этой дороге — касания: в native-слое их нет вовсе.
23. **Смена темы перерисовывает окно (закрыт 2026-12-08):** тема красит фон окна и вид каждого контрола, а текст меняет цвет вместе с темой. Раньше текст оставался в старом цвете до перемещения или ресайза окна: абзац SkParagraph помнит цвет своего текстового блоба, поэтому блоб старого цвета рисовался снова и снова. Теперь абзац строится заново, когда текст меняет цвет, а метрики текста остаются прежними.
24. **Варианты кнопки (закрыт 2026-12-08):** `ButtonVariant` — `solid`, `outline` и `minimal`; вариант живёт в свойстве `variant`, а кнопка вешает класс CSS своего варианта сама, поэтому вид варианта решает тема, как и вид намерения. Тема в стиле Blueprint красит outline без заливки, с рамкой намерения и текстом намерения, а minimal — без заливки, без рамки и с текстом намерения. Форма рамки осталась свойством кнопки (`cornerRadius`), как и в GTK, где стиль и форма — разные вещи.
25. **Обрезка текста (закрыт 2026-12-08):** `Ellipsize` — `none`, `start`, `middle` и `end`; режим живёт в наследуемом свойстве `UIElement.ellipsize`, поэтому он достаётся метке кнопки, а своё значение метки важнее. Текст, что не влезает в комнату, режется по первой строке и становится одной строкой, а «…» встаёт на место отрезанной части. Свойство есть и в CSS, поэтому тема может написать правило на любой класс. Дальше по этой дороге — автоматические классы `.start`, `.middle` и `.end`, как в GTK (п. 36 §4).
26. **Список и дерево на контроллерах (закрыт 2026-12-08):** контрол с предметами отвечает на пресс через жест щелчка и контроллер движения указателя; нажатие выбирает строку, отпускание говорит о щелчке, строка под указателем подсвечивается. Контейнер объявляет, что отвечает на пресс своих детей (`takesPressOfChildren`), поэтому жест начинается на прессе текста внутри строки, а пресс кнопки в строке остаётся кнопке. Дальше по этой дороге — перестановка предметов перетаскиванием (п. 37 §4).
27. **Сплит-views (закрыт 2026-12-09):** `NavigationSplitView` и `OverlaySplitView` по образцу `AdwNavigationSplitView` и `AdwOverlaySplitView` — база современных приложений. Сайдбар или панель поверх содержимого: граница между частями тянется, окно узкое сворачивает панель, а панели, которой не хватает места, налезает на соседа с тенью. Общая механика — во внутренней базе `SplitViewBase`, тема красит оба вида через CSS.
28. **Релиз 0.4.0 (подготовлено 2026-12-09):** версия пакета поднята до 0.4.0, секция `0.4.0` в changelog на месте (в ней сплит-views), а секция `0.3.0` осталась опубликованной. Дистрибуция `../duix-publish` пересобрана и несёт новые виджеты, пример и гайды. Native-библиотеки не менялись: ABI 12, байты те же, поэтому staging-комплект пересобран под новое имя — `build/release/artifacts/duix-staging-0.4.0.zip` и `staging-manifest.json`. Осталась публикация: `dart pub publish --directory ../duix-publish`.
29. **Текст без комнаты (закрыт 2026-12-09):** раскладка текста не спрашивается у
    backend, когда для текста нет места: метка без комнаты меряется в ноль и не
    рисуется. Нативный backend не умеет строить раскладку без ширины, и окно падало
    на живом ресайзе, когда панель сплит-view сжималась до нуля.
30. **Брейкпойнты и щелчок мимо панели (закрыт 2026-12-09):** `BreakpointView`
    по образцу `AdwBreakpointView` of libadwaita — вид, что меняет состояние
    других виджетов, когда окно пересекает контрольную точку: условие на
    размер окна и набор сеттеров, что пишут значения в свойства виджетов, пока
    условие выполнено, а потом возвращают прежние значения. Значение сеттера
    должно иметь тип свойства. Плавающая панель сплит-view убирается щелчком
    мимо неё, и щелчок до содержимого под ней не доходит.
31. **Команды и горячие клавиши (закрыт 2026-12-11):** `Command` — действие
    программы с `canExecute` и `execute`, — и реестр сочетаний клавиш окна.
    Кнопка, пункт меню и горячая клавиша выполняют одну и ту же команду, и
    контрол команды, которая не может идти, выключен. Пункт меню показывает
    горячую клавишу своей команды.
32. **Меню программы (закрыт 2026-12-11):** `MenuBar` — полоса заголовков
    меню, где заголовок открывает своё меню под собой. Команды пунктов живут
    в реестре сочетаний программы, поэтому горячая клавиша работает в каждом
    окне, а у заголовка может быть своя горячая клавиша (`Alt+F`).
33. **Форма указателя (закрыт 2026-12-11):** `Cursor` — формы указателя:
    I-beam в поле текста, стрелки изменения размера у границы сплит-view,
    рука над ссылкой. Форма — наследуемое свойство элемента, а окно следит
    за элементом под указателем.

34. **Релиз 0.4.0 (собран 2026-12-12):** native ABI вырос до 14, поэтому нужны пересобранные библиотеки для всех платформ — они собраны: Windows x64 локально, Linux x64 и macOS arm64 в прогоне CI `48838204624`, все три задачи успешны, все три библиотеки лежат в `build/dist/`. Дистрибуция `../duix-publish` собрана заново и проходит `dart pub publish --dry-run` без единого предупреждения. Осталось опубликовать 0.4.0 на pub.dev: там теперь 0.1.0, 0.2.0 и 0.3.0.

Кодовая работа: слой 0 закрыт, идёт слой 1 — простые элементы ввода.
`TextArea` (п. 20) закрыт 2026-11-28: многострочный ввод с переносом по
словам, вертикальной прокруткой и Shift+Enter. `CheckBox` (п. 12) закрыт
2026-11-28: флажок с двумя состояниями, галочкой и текстом метки. `RadioButton`
с группой radio (п. 13) закрыт 2026-11-28: кнопки группы, выбор в свойстве
группы, стрелки и focus scope. `Switch` с анимацией (п. 14) закрыт 2026-11-28: дорожка, бегунок и его
скольжение. `Slider` (п. 15) закрыт 2026-11-28: дорожка, бегунок,
drag и клавиатура. `ProgressBar` (п. 16) закрыт 2026-11-29: дорожка,
доля сделанного и едущий сегмент. `Separator` (п. 17) закрыт 2026-11-29: тонкая линия через `drawLine`.
`Spacer` (п. 18) закрыт 2026-11-29: пустое место и флаг расширения.
`Image` / `Icon` (п. 19) закрыт 2026-11-29: контролы картинки и иконки
поверх готовой растровой подсистемы; картинку можно брать с диска —
файл читает окно.
Темирование закрыто 2026-11-30 в восемь шагов: `StateValue`, `Theme`,
`ThemeToken`, неявные стили и наследование тем; визуальные свойства на
состояние у всех контролов, включая поля ввода — у `TextBox` и `TextArea`
шесть цветов каждый: текст, фон, выделение, каретка и набор IME. Тема
красит и само окно: его фон — такое же свойство, как и цвета контролов.
В пакете лежат готовые темы в стиле Mac OS X Aqua: светлая и тёмная.
Тема красит и форму: радиус углов, цвет обводки и её толщину у кнопки и полей ввода, у рамки и флажка.
Окно при запуске больше не мигает: native-окно создаётся скрытым и появляется вместе с первым кадром, а C ABI версии 7 отдаёт состояние окна через `dui_window_is_visible()` (2026-11-30).
Документация по расширению набора лежит в `doc/`: как написать новый виджет и как написать тему (2026-11-30).
Ссылка `Hyperlink` (п. 21) закрыта 2026-11-30: текст-ссылка с кликом, фокусом и подчёркиванием; готовая тема Aqua красит её акцентным цветом.
Контейнер с заголовком `GroupBox` (п. 22) закрыт 2026-11-30: рамка вокруг содержимого и заголовок, который стоит на её верхнем краю.
Слой 2 начат 2026-11-30: список `ListView` и `ListBox` (п. 23) с цепочкой моделей — модель предметов, модель фильтра и модель выделения.
Поле со списком `ComboBox` (п. 24) закрыто 2026-12-01: список предметов открывается в popup-слое окна, выбор едет за предметами модели, а Escape возвращает выбор.
Меню `Menu`, `PopupMenu` и `ContextMenu` (п. 25) закрыто 2026-12-01: меню открывается в popup-слое окна, по правой кнопке указателя открывается контекстное меню.
Дерево `TreeView` (п. 26) закрыто 2026-12-01: узлы раскрываются маркером и стрелками, а выбор едет за узлами.
Сигналы по образцу GTK закрыты 2026-12-02: список и дерево стоят на общем контракте `ItemSignals`, реагируют на двойной щелчок и сообщают о щелчке, выборе и раскрытии узла; модель предметов и модель фильтра тоже сообщают о своих изменениях.
Документация пакета закрыта 2026-12-02: `doc/usage.md`, `doc/app.md`, `doc/controls.md`, `doc/deployment.md` и `doc/roadmap.md` — про использование набора, про построение приложения, каталог виджетов, развёртывание и дорожную карту.
Бокс `Box` (п. 29) закрыт 2026-12-07: ряд или столбец по образцу `GtkBox` — ориентация, промежуток, одинаковый размер по оси, поля и методы `append`, `prepend`, `appendAfter`, `remove` и `reorderAfter`.
Слой 3 закрыт 2026-12-12: панель с переносом строк `WrapPanel` (п. 30, по образцу `AdwWrapBox`), холст `Canvas` (п. 31, по образцу `GtkFixed`), сетка равных ячеек `UniformGrid` (п. 32, по образцу `UniformGrid` of WPF), контейол с произвольными панелями `Splitter` (п. 33), раскрываемая область `Expander` (п. 34) и трансформация рисунка `RenderTransform` (п. 35, C ABI 19) сделаны.
Темы Mac OS X Jaguar закрыты 2026-12-07: `aquaLightTheme` рисует вид Jaguar, `aquaDarkTheme` — вид Graphite, обе красят тело контрола, ореол фокуса, стрелки полосы прокрутки и пульсирующую кнопку по умолчанию.
Окно рисует только повреждённую область с 2026-12-07: кадр перерисовывает часть окна, которая изменилась, а native-часть чистит и копирует только эту часть (native ABI версии 9).
Слой тем в стиле CSS сделан 2026-12-07: тема держит таблицу стилей, правило называет контрол по типу, по id и по классу, а значение ложится в то же свойство, что и стиль темы. Следом — кэш растеризованного вида контрола, он снимает основную часть стоимости кадра без GPU.
Слой 1 закрыт 2026-11-30: последним в нём был контейнер с заголовком `GroupBox`.
Дальше — слой 2: вкладки с заголовками (п. 27) и таблица (п. 28). Свой слой ресурсов наподобие winforms resources или
GLib resources отложен. Полный список виджетов и подсистем — в §7.1.
Focus ring флажков и radio-кнопок теперь рисуется вокруг самой метки, а не
вокруг всего контрола (2026-11-28).
Пункт 7 «Направление раскладки» закрыт полностью: часть A (направление в
дереве, зеркалирование раскладки, логическое выравнивание, right-to-left
текст в поле и прокрутка) и часть B (направление абзаца в native backend,
native ABI версии 6).

GPU backend сделан на Ganesh и Vulkan (этап 102); осталось перевести на него сборку Skia, CI и дистрибуцию — п. 31 §4.

### 7.1. Список виджетов к реализации

Сейчас в пакете: `Label`, `TextBox`, `TextArea`, `CheckBox`, `RadioButton`, `RadioGroup`, `Button`, `Border`, `ContentPresenter`,
`ContentControl`, `TemplatedControl`, `TemplatePart`, `ItemsControl`
(+ `VirtualizingStackPanel`), `ScrollBar`, `ScrollViewer`, `PopupLayer`,
`SelectionModel`, `Path`, `Box`, `StackPanel`, `DockPanel`, `Grid`. Для настоящего
UI-кита этого мало, но порядок работ определяется не списком виджетов, а
подсистемами, без которых их нельзя построить.

**Слой 0 — подсистемы (блокируют всё остальное):**

1. **Графика.** Сейчас `DrawingContext` умеет только заливку прямоугольника,
   скруглённого прямоугольника, текст и clip. Нужны: контур и обводка
   (`drawPath`, `drawLine`), прозрачность и блендинг, тени, растровое
   изображение (`drawImage` — нужна native-декодировка PNG и загрузка
   текстуры в Skia). Без этого нет ни иконок, ни картинок, ни разделителей,
   ни рамок ползунков. **Часть A закрыта (2026-11-27):** обводка (`Paint.strokeWidth`)
   и прямые линии (`drawLine`), native ABI версии 3. **Часть B закрыта (2026-11-27):**
   растровое изображение (`drawImage`) с native-декодировкой PNG, native ABI версии 4.
   **Часть C закрыта (2026-11-28):** контур (`Path` и `drawPath`), прозрачность (`Paint.opacity`), режимы наложения (`Paint.blendMode`) и тень (`Paint.shadow`), native ABI версии 5.
   **Часть D закрыта (2026-12-12):** прозрачность контекста (`pushOpacity` и
   `popOpacity`) — она умножается на прозрачность каждой краски под ней,
   поэтому гаснет сразу всё дерево.
   **Часть D закрыта (2026-12-12):** прозрачность контекста (`pushOpacity` и
   `popOpacity`) — она умножается на прозрачность каждой краски под ней,
   поэтому гаснет сразу всё дерево.
2. **Popup-слой.** Всплывающие окна нужны ComboBox, меню, Tooltip и
   контекстному меню: отдельный слой поверх содержимого окна со своим
   layout, своим clip и перехватом кликов, плюс позиционирование у курсора
   или у элемента. **Готово (2026-11-27):** `PopupLayer` и `Window.overlay`.
   Всплывающее окно живёт внутри окна; настоящее окно ОС — отдельная работа.
   **Доделано (2026-12-12):** у popup'а есть стрелка, что показывает на
   владельца, и анимация: popup проявляется и гаснет, как popover в Blueprint.
3. **Шаблоны для любого контрола.** ~~Сейчас `ControlTemplate` поддержан только
   для `Button` (`ControlTemplate<Button>`).~~ **Готово (2026-11-27):** механика
   шаблона живёт в `TemplatedControl`, `ContentControl` её наследует, шаблон
   задаётся любому контролу через его собственное свойство.
   **Доделано (2026-11-28):** своё template-свойство есть не только у кнопки:
   `Label.templateProperty`, `Border.templateProperty` и `ScrollBar.templateProperty` —
   шаблон есть у каждого виджета, который рисует свой вид.
   **Доделано (2026-11-28):** `TextBox` и `ScrollViewer` тоже шаблонизированы, но по
   модели template parts: контрол отдаёт шаблону именованную часть (`text` у `TextBox`,
   `content`, `horizontalScrollBar` и `verticalScrollBar` у `ScrollViewer`), а шаблон её
   размещает. Содержимое контрола при этом не заменяется.
4. **Отдельный `ScrollBar`.** Полосы прокрутки встроены в `ScrollViewer`;
   как самостоятельный виджет он нужен и пользователям, и как основа для
   ComboBox и ListView. **Готово (2026-11-27):** `ScrollBar` — отдельный
   контрол, `ScrollViewer` построен на двух таких контролах.
5. **Модель выделения** (`SelectionModel`): выделенные элементы, множественное
   выделение, клавиатурная навигация, перенос фокуса и выделения. Это
   подсистема, а не виджет: на ней стоят ListView, TreeView, ComboBox.
   **Готово (2026-11-27):** `SelectionModel` с одиночным и множественным
   выделением, якорем диапазона и переходами клавиатурой.
6. **Мосты accessibility**: UI Automation, NSAccessibility, AT-SPI.
7. **Направление раскладки** (`FlowDirection`): left-to-right и right-to-left.
   **Часть A закрыта (2026-11-28):** направление — наследуемое свойство
   дерева (`UIElement.flowDirection`, значение по умолчанию —
   left-to-right), логическое выравнивание `start`/`end` (`HorizontalAlignment`)
   и зеркалирование раскладки: горизонтальная панель, док, текст поля,
   горизонтальная полоса прокрутки, вертикальная полоса вьюпорта и
   содержимое вьюпорта. Направление окна достаётся его содержимому, а
   собственное значение элемента важнее наследованного.
   **Часть B закрыта (2026-11-28):** направление абзаца в native backend —
   `DuiTextLayoutOptions.direction` и `SkParagraph::setTextDirection`, native
   ABI версии 6. Направление абзаца — базовое направление текста: оно
   решает, где стоят прогоны строки, а сами прогоны сохраняют свой
   порядок (иврит читается справа налево и в left-to-right абзаце).
8. **Команды и горячие клавиши (закрыт 2026-12-11):** `Command`
   (`lib/src/command.dart`) — действие программы с `canExecute` и `execute`,
   и `HotkeyRegistry` (`lib/src/hotkey.dart`) — реестр сочетаний клавиш окна.
   Кнопка, пункт меню и горячая клавиша выполняют одну и ту же команду, и
   контрол команды, которая не может идти, выключен. Без этого меню
   приложения и диалоги пришлось бы писать вручную.
9. **Стек отмены** (`UndoStack`): отмена и повтор правок (Ctrl+Z /
   Ctrl+Shift+Z). Нужен `TextBox`, `TextArea` и `RichText`: без него правку
   текста нельзя откатить. **Готово (2026-12-11):** `UndoStack`
   (`lib/src/undo_stack.dart`) — стек изменений, которые можно отменить: запись
   (`UndoRecord`) знает, как отменить своё изменение и как вернуть его, а
   соседние записи одного вида сливаются в один шаг. Текстовый буфер держит
   такой стек у себя и кладёт в него каждую правку текста, поэтому `TextBox` и
   `TextArea` отменяют правку по Ctrl+Z и возвращают её по Ctrl+Shift+Z, а
   каретка возвращается на место. `RichText` в наборе пока нет — он возьмёт тот
   же стек.
10. **Форма указателя** (`Cursor`): I-beam в поле текста, стрелки изменения
    размера у границы сплит-view и у `Splitter`, рука над ссылкой.
    **Готово (2026-12-11):** `Cursor` (`lib/src/cursor.dart`) — формы, которые
    знает система: стрелка, I-beam, рука, стрелки изменения размера в обе
    стороны и по диагонали, перенос, часы, крест и запрет. Форма — наследуемое
    свойство `UIElement.cursor`, а окно следит за элементом под указателем и
    говорит хосту форму. Поле текста, ссылка и граница сплит-view держат свои
    формы. Native-часть выросла до ABI 13.
11. **Drag & drop**: перенос данных между элементами. События есть в
    native-части (этап 8.2), модели источника, цели и формата переносимых
    данных в дереве ещё нет.
12. **Контроллеры событий и жесты** (`EventController`): объект, который
    прикрепляется к элементу или к окну и слышит событие в той фазе
    распространения, которую назвал, — так же, как `GtkEventController`
    в GTK. **Готово (2026-12-08):** фазы `capture`, `target` и `bubble`,
    прикрепление к элементу и к окну, остановка распространения через
    `args.handled`, фаза каждого события на свой вкус
    (`EventController.phaseOf`). **Контроллер перетаскивания
    (2026-12-08):** `DragController` ведёт указатель, пока кнопка
    нажата, и говорит о начале, движении, конце и отмене жеста; полоса
    прокрутки и ползунок тащат бегунок через него. **Контроллер движения
    указателя (2026-12-08):** `MotionController` говорит о входе,
    выходе и движении указателя; указатель приходит над любым элементом,
    а не только над контролом. **Жесты (2026-12-08):** `GestureController` узнаёт форму и забирает последовательность указателя, `GestureGroup` соревнует жесты за указатель, а готовые жесты — `ClickGesture`, `DragGesture` и `SwipeGesture`. Осталось: касания в native-слое.

**Темирование (подсистема, делается в восемь шагов):**

- **Шаг 1 (закрыт 2026-11-29).** `StateValue<T>` — значение, которое зависит от состояния контрола; `Theme` — набор стилей и токенов; `ThemeToken<T>` — именованное значение темы, о котором говорят программа и пакет темы; неявные стили темы; наследование тем по дереву, по окну и по программе; визуальные свойства на состояние у `Button`, `CheckBox` и `Switch`.
- **Шаг 2 (закрыт 2026-11-29).** Цвет текста стал состоянием, а не одним цветом: `Label.color`, `CheckBox.color`, `Switch.color` и `RadioButton.color` держат `StateValue<Color>`. Круг и точка radio-кнопки и цвета ползунка стали свойствами. Визуальные свойства при этом есть не у всех контролов: на этом шаге у `ProgressBar`, `ScrollBar`, `Separator`, `Border` и полей ввода цвета ещё были зашиты в код.
- **Шаг 3 (закрыт 2026-11-29).** Заливка рамки и линия разделителя стали состояниями, у индикатора работы и полосы прокрутки цвета дорожки и бегунка стали свойствами. Тему на этом шаге красили все контролы, кроме полей ввода.
- **Шаг 4 (закрыт 2026-11-29).** Визуальные свойства у полей ввода: у `TextBox` и `TextArea` по шесть цветов — текст, фон, выделение, каретка и набор IME, — и все они держат `StateValue<Color>`. На этом шаге оставалось: готовые темы отдельным пакетом, тёмная и светлая темы из коробки.
- **Шаг 5 (закрыт 2026-11-30).** Фон окна стал свойством: `Window.background` держит `StateValue<Color>`, окно — владелец свойств, а стиль темы `Style<Window>` красит само окно. Значение, которое задала программа, сильнее стиля темы. Осталось: готовые темы из коробки.
- **Шаг 6 (закрыт 2026-11-30).** В пакете лежат готовые темы в стиле Mac OS X Aqua: `aquaLightTheme` и `aquaDarkTheme`, `aquaTheme(isDark: ...)` для выбора темы по режиму и токен `aquaAccentToken` с акцентным цветом темы. Цвет кольца фокуса стал свойством `Control.focusRingColorProperty`, поэтому тема красит и кольцо. Осталось: другие готовые темы и тема-пакет для чужих тем.
- **Шаг 7 (закрыт 2026-11-30).** Форма стала свойством: у кнопки и полей ввода есть `cornerRadiusProperty`, `borderColorProperty` и `borderWidthProperty`, и тема даёт им скруглённые углы и рамку своего стиля. Готовые темы Aqua красят ими кнопку и поля. Осталось: форма рамки, флажка и полосы прокрутки.
- **Шаг 8 (закрыт 2026-11-30).** Форма рамки и флажка стала свойством: у рамки есть `cornerRadiusProperty`, `borderColorProperty` и `borderWidthProperty`, у флажка — `boxRadiusProperty` и `boxBorderWidthProperty`. Готовые темы Aqua красят ими рамку и флажок. Осталось: заливка отмеченного флажка акцентным цветом.
- **Шаг 9 (закрыт 2026-12-07).** Вид тела стал общей подсистемой: `ControlLook` (`lib/src/control_look.dart`) держит градиент, блик и тень, и каждый контрол, который рисует своё тело, держит вид в своём свойстве (`Button.lookProperty`, `CheckBox.lookProperty`, `Slider.lookProperty` и так далее) через миксин `ControlLookMixin<T>`. Ореол фокуса (`Control.focusRingGlow`), стрелки полосы прокрутки (`ScrollBar.showsArrows`) и пульсирующая кнопка по умолчанию (`Button.isDefault`) — часть образа Mac OS X. Осталось: заливка отмеченного флажка акцентным цветом.
- **Шаг 11 (закрыт 2026-12-08).** Смена темы перерисовывает окно целиком, и текст меняет цвет вместе с темой: тема красит фон окна и вид каждого контрола, а текст берёт цвет темы. Раньше текст оставался в старом цвете до перемещения или ресайза окна — абзац SkParagraph помнит цвет своего текстового блоба, поэтому блоб старого цвета рисовался снова и снова. Теперь абзац строится заново, когда текст меняет цвет, а метрики текста остаются прежними. Осталось: касания в native-слое.
**Слой 1 — простые элементы ввода** (по одной сессии, native-работ нет):

12. `CheckBox` — два состояния, галочка. **Готово (2026-11-28):** состояние `isChecked` в системе свойств (двусторонняя связь с моделью), переключение кликом и пробелом, галочка и текст метки рядом, квадрат у начала контрола, выключенное состояние серым, своя роль в дереве семантики, focus ring
    вокруг квадрата с зазором в один пиксель.
13. `RadioButton` + группа radio — нужен контейнер с focus scope и общей
    группой. **Готово (2026-11-28):** `RadioGroup` — контейнер с focus
    scope, который владеет выбором группы: значение отмеченной кнопки
    живёт в свойстве группы и связывается с моделью; кнопки группы не
    отмечаются вместе, стрелки ходят по кнопкам и ведут за собой фокус,
    вложенная группа владеет своими кнопками, круглое focus ring вокруг
    кружка с зазором в один пиксель.
14. `Switch` / `ToggleButton` — переключатель с анимацией. **Готово (2026-11-28):**
    `Switch` рисует дорожку и бегунок, бегунок едет по дорожке при смене
    состояния, а состояние `isChecked` живёт в системе свойств (двусторонняя
    связь с моделью); прогресс бегунка — свойство `progress`, своя
    роль в дереве семантики, focus ring-капсула вокруг дорожки.
15. `Slider` — drag ползунка плюс клавиатура, тот же жест, что у полосы
    прокрутки. **Готово (2026-11-29):** дорожка и бегунок, бегунок
    тянется за указателем, клик по дорожке ставит бегунок под курсором,
    стрелки и page-клавиши двигают значение, Home и End берут края
    диапазона; значение в системе свойств (двусторонняя связь с моделью),
    шаг и диапазон, своя роль в дереве семантики, focus ring-капсула
    вокруг бегунка.
16. `ProgressBar` — детерминированный и неопределённый. **Готово (2026-11-29):**
    дорожка, которая заливается на долю сделанного (`value` от нуля до
    единицы, двусторонняя связь с моделью), и неопределённый режим
    (`isIndeterminate`), где сегмент едет по дорожке на
    `ValueAnimation`; своя роль в дереве семантики, значение идёт в
    дерево процентом.
17. `Separator` — разделитель, требует `drawLine`. **Готово (2026-11-29):**
    тонкая линия между частями раскладки, горизонтальная или вертикальная,
    толщина и цвет — свойства контрола, своя роль в дереве семантики;
    разделитель почти не занимает места в раскладке.
18. `Spacer` — пустое пространство в контейнере, почти бесплатно. **Готово (2026-11-29):**
    элемент, который не занимает места сам и берёт остаток панели; флаг
    `isExpanding` у элемента, `StackPanel` делит остаток между
    расширяющимися детьми, дети после разделителя уезжают к краю.
19. `Image` / `Icon` — требует слой 0 (растровая графика). **Готово (2026-11-29):**
    контрол `Image` показывает картинку из готовой картинки или из байтов
    PNG, которые декодирует backend окна; режим `ImageFit` решает, как
    картинка занимает прямоугольник, а `Icon` — маленькая картинка в
    квадрате. **Обновлено (2026-12-11):** `Icon` — иконка темы: она называет
    иконку и берёт её картинку из темы окна, стоит в квадрате и берёт цвет
    контрола; набор Phosphor (MIT) вложен в пакет, а кнопка умеет показывать
    иконку вместо текста. **Обновлено (2026-12-12):** иконки красит тема — тип
    `icon` в таблице стилей и правила с предком, поэтому иконки тёмной темы
    светлые, а иконка кнопки берёт цвет темы, если программа не поставила свой.
20. `TextArea` — многострочный ввод. **Готово (2026-11-28):** перенос по
    словам в ширину поля, вертикальная прокрутка с полосой, Shift+Enter,
    переход каретки между строками стрелками, Home и End по строке, IME по
    нескольким строкам. Общий каркас редактирования вынесен в `TextEditor`,
    его делят `TextBox` и `TextArea`. **Обновлено (2026-12-12):** у полей
    текста есть семейство шрифта — `fontFamily`, и то же свойство
    `font-family` в таблице стилей. **Обновлено (2026-12-12):** поле, что
    прокручивает текст, не растёт на весь документ: оно берёт комнату, которая
    у него есть, и минимальную комнату, когда её нет; `ScrollViewer` ведёт себя
    так же.
21. `Hyperlink` — метка-ссылка: клик, hover и focus, подчёркивание. **Готово
    (2026-11-30):** контрол `Hyperlink` (`lib/src/hyperlink.dart`) — текст,
    который активируется кликом и клавишами Space и Enter, под указателем
    берёт фокус, а подчёркивание стоит под базовой линией; цвет текста —
    свойство `StateValue<Color>`, готовая тема Aqua красит ссылку акцентным
    цветом; своя роль в дереве семантики.
22. `GroupBox` — контейнер с заголовком вокруг содержимого. **Готово
    (2026-11-30):** контрол `GroupBox` (`lib/src/group_box.dart`) — рамка
    вокруг содержимого и заголовок, который стоит на её верхнем краю и
    разрывает его; цвет заголовка и цвет рамки — свойства со значением
    для каждого состояния контрола, готовая тема Aqua даёт рамке
    скруглённые углы своего стиля; своя роль в дереве семантики.

**Слой 2 — списки и выбор:**

23. `ListView` / `ListBox` — на базе `ItemsControl` с моделью выделения. **Готово
    (2026-11-30):** цепочка моделей, как в списке рабочего стола: список
    держит модель выделения, модель выделения — модель фильтра, модель
    фильтра — модель предметов. `ListModel<T>` (`lib/src/list_model.dart`) — данные
    и изменения предметов, `FilterModel<T>` (`lib/src/filter_model.dart`) —
    видимые предметы и перевод их номеров, `SelectionModel.source` — источник,
    за которым выделение едет. `ListView` (`lib/src/list_view.dart`) показывает
    предметы, отмечает выбранные, ходит по ним стрелками и активирует
    выбранный предмет; `ListBox` — тот же список в рамке. С 2026-12-02 список
    стоит на общем контракте сигналов и выбирает предмет двойным щелчком.
24. `ComboBox` — поле, которое показывает выбранный предмет и открывает
    список предметов. **Готово (2026-12-01):** `ComboBox`
    (`lib/src/combo_box.dart`) держит ту же цепочку моделей, что и список, —
    модель предметов, модель фильтра и модель выделения, — а список предметов
    показывает popup-слой окна. Клик, пробел и Enter открывают список,
    стрелки двигают выбор, клик по предмету выбирает его и закрывает список,
    Escape возвращает выбор и закрывает список.
25. `Menu`, `PopupMenu`, `ContextMenu` — **Готово (2026-12-01):** `Menu`
    (`lib/src/menu.dart`) — список пунктов с текстом, текстом горячей клавиши,
    галочкой состояния и разделителями; меню держит фокус, стрелки ходят по
    пунктам, Enter выбирает пункт. `PopupMenu` (`lib/src/popup_menu.dart`)
    показывает меню в popup-слое окна — под элементом или в точке указателя,
    — а `ContextMenu` открывается по правой кнопке указателя над своим
    элементом.
26. `TreeView` — **Готово (2026-12-01):** `TreeNode`
    (`lib/src/tree_node.dart`) держит значение и детей и знает свой уровень,
    а `TreeView` (`lib/src/tree_view.dart`) показывает видимые узлы и держит
    выбор. Узел с детьми отмечен маркером: маркер и правая стрелка открывают
    узел, левая стрелка закрывает его или переходит к родителю, пробел
    открывает и закрывает узел, Enter выбирает его. С 2026-12-02 дерево
    выбирает узел двойным щелчком и сообщает о раскрытии и закрытии узла.
27. `TabControl` с заголовками — переключение содержимого плюс свой layout
    заголовков. **Готово (2026-12-12):** `TabControl` и `Tab`
    (`lib/src/tab_control.dart`) — страницы тетради под своими заголовками:
    страница держит содержимое и данные заголовка (заголовок и иконку),
    контрол рисует заголовки сам и показывает содержимое выбранной страницы;
    клик и клавиатура выбирают страницу, место заголовков задаёт `tabPosition`,
    тема красит заголовки через свойства контрола и через тип `tab-control`
    в таблице стилей.
28. `DataGrid` — таблица с колонками, сортировкой и выделением. **Готово
    (2026-12-12):** `DataGrid` и `DataGridColumn` (`lib/src/data_grid.dart`) —
    таблица как список с несколькими колонками, как `GtkColumnView` в GTK4 и как
    таблица в BlueprintJS: колонки задаёт программа (заголовок, ширина, значение
    ячейки, ключ сортировки или компаратор), клик по заголовку ставит строки в
    порядок колонки, а клик по строке выбирает её. Сортировка не трогает выбор,
    выбор ходит по строкам стрелками, а тема красит таблицу через свойства
    контрола и через тип `data-grid` в таблице стилей. Ячейка держит текст
    или свой виджет, а таблица листается внутри и вбок: полоса заголовков стоит
    на месте, а колонки, что шире места, уходят под следующую. Правый клик по
    строке открывает меню строки, а выбор стоит много: `Shift` со стрелками
    расширяет его, `Ctrl+A` выбирает все строки, а `Ctrl` и `Shift` с
    кликом выбирают много строк. Ширину колонки меняет разделитель между
    колонками.

**Слой 3 — компоновка:**

29. `Box` — ряд или столбец по образцу `GtkBox`. **Готово (2026-12-07):**
    контейнер `Box` (`lib/src/box.dart`) ставит детей в ряд или в столбец:
    `orientation`, `spacing`, `homogeneous` даёт всем детям одинаковый размер
    по оси, поля задаются `margins` или по сторонам (`marginTop`,
    `marginBottom`, `marginLeft`, `marginRight`); дети добавляются, вставляются
    и переставляются методами `append`, `prepend`, `appendAfter`, `remove` и
    `reorderAfter`, а перестановка не размонтирует ребёнка.
30. `WrapPanel` — перенос строк. **Готово (2026-12-12):**
    контейнер `WrapPanel` (`lib/src/wrap_panel.dart`) переносит детей по
    строкам, как `AdwWrapBox` of libadwaita: дети стоят в ряд, и новая
    строка начинается там, где следующий ребёнок уже не влезает;
    `orientation` выбирает строки или столбцы, `spacing` — промежуток между
    детьми в строке, `lineSpacing` — между строками.
31. `Canvas` — абсолютное позиционирование. **Готово (2026-12-12):**
    контейнер `Canvas` (`lib/src/canvas.dart`) ставит детей по их координатам,
    как `GtkFixed` of GTK: `Canvas.put` задаёт точку ребёнка, `Canvas.setLeft`
    и `Canvas.setTop` — сторону точки, а `Canvas.setWidth` и
    `Canvas.setHeight` — размер ребёнка.
32. `UniformGrid` — равные ячейки. **Готово (2026-12-12):**
    контейнер `UniformGrid` (`lib/src/uniform_grid.dart`) делит свою комнату на
    равные ячейки, как `UniformGrid` of WPF: `columns` и `rows` говорят, сколько
    ячеек, нулевой счёт считается по детям, `spacing` держит ячейки друг от
    друга, а дети заполняют свою ячейку.
33. `Splitter` — перетаскиваемая граница между областями. **Готово (2026-12-12):**
    контрол `Splitter` (`lib/src/splitter.dart`) делит свою комнату между
    произвольным числом панелей: панели стоят в ряд или в столбец
    (`orientation`), а между каждой парой панелей стоит граница, которую
    можно тянуть. Панели делят комнату пропорционально, так что окно,
    меняющее размер, сохраняет их соотношение; размер панели задаёт
    программа (`setPaneSize`), а панель не сжимается меньше `minPaneSize`.
34. `Expander` — раскрываемая область. **Готово (2026-12-12):** контрол
    `Expander` (`lib/src/expander.dart`) — область, которая открывается и
    закрывается под заголовком: щелчок по заголовку и клавиши Enter и
    Space открывают и закрывают её, стрелка заголовка говорит, что
    происходит, а область растёт и сжимается с анимацией.
35. `RenderTransform` — масштаб, поворот и перенос элемента. **Готово
    (2026-12-12):** `Transform` (`lib/src/transform.dart`) — сдвиг, масштаб и
    поворот, а свойство `renderTransform` у элемента меняет рисунок элемента
    и его потомков, но не место в раскладке. Трансформация идёт по
    native-рисованию (C ABI 19), и указатель берёт её назад, так что
    элемент под масштабом остаётся самим собой.

**Сплит-views (готово 2026-12-09):** `NavigationSplitView`
    (`lib/src/navigation_split_view.dart`) — окно с сайдбаром и содержимым,
    `OverlaySplitView` (`lib/src/overlay_split_view.dart`) — содержимое с
    панелью поверх него. Общая механика — во внутренней базе
    `SplitViewBase`, границу рисует и тянет `SplitHandle`, тема красит
    оба вида через CSS: `background`, `handle-color`, `shadow-color`,
    `shadow-blur`.

**Брейкпойнты (готово 2026-12-09):** `BreakpointView`
    (`lib/src/breakpoint_view.dart`) — вид, что меняет состояние других
    виджетов, когда окно пересекает контрольную точку, по образцу
    `AdwBreakpointView` of libadwaita. Условие (`BreakpointCondition`) — предел
    ширины или высоты окна, а `BreakpointSetter` пишет значение в свойство
    другого виджета, пока условие выполнено.

**Слой 4 — текст и ввод данных:**

36. `RichText` с `TextSpan` — жирный, курсив, цвет, ссылки. **Готово (2026-12-12):**
    контрол `RichText` (`lib/src/rich_text.dart`) показывает текст, части
    которого имеют свой вид: `TextSpan` (`lib/src/text_span.dart`) держит
    текст своей части и вид этой части, а span под другим span'ом берёт вид
    того, кто его держит. Span с `href` — ссылка: клик зовёт
    `onLinkActivated`. Раскладка текста native научилась span'ам (SkParagraph
    их умеет), поэтому C ABI вырос до 15.
37. `SelectableLabel` — метка с выделением и копированием. **Готово (2026-12-12):**
    контрол `SelectableLabel` (`lib/src/selectable_label.dart`) показывает текст,
    который можно выбрать указателем и скопировать: выбор стоит под текстом,
    метка берёт фокус, `Ctrl+A` выбирает весь текст, а `Ctrl+C` кладёт выбранное
    в буфер обмена.
38. `PasswordBox` — маскированный ввод. **Готово (2026-12-12):**
    контрол `PasswordBox` (`lib/src/password_box.dart`) — поле `TextBox`,
    которое показывает маску вместо текста: знак маски задаёт свойство
    `mask`, а нулевая маска показывает текст как есть. Текст поля не попадает
    в дерево семантики.
39. `SearchField` — поле поиска с кнопкой очистки. **Готово (2026-12-12):**
    `SearchField` (`lib/src/search_field.dart`) — поле поиска: знак `×` в конце
    поля убирает текст, Escape убирает текст тоже, а программа слышит про каждое
    изменение текста (`addSearchHandler`) и ищет, пока человек печатает.
40. `NumberField` — числовой ввод со стрелками. **Готово (2026-12-12):**
    `NumberField` (`lib/src/number_field.dart`) — поле числа: текст поля и есть
    истина числа, знаки в конце поля и стрелки меняют число на шаг, границы
    (`minimum`, `maximum`) держат его в узде.
41. `DatePicker` и `TimePicker` — календарь и время во всплывающем окне.
    **Готово (2026-12-12):** `DatePicker` (`lib/src/date_picker.dart`) и
    `TimePicker` (`lib/src/time_picker.dart`) — поля, под которыми открывается
    календарь с днями месяца или список часов и минут. Общая основа —
    `PickerField` (`lib/src/picker_field.dart`): поле показывает значение и
    открывает popup под собой. Календарь показывает дни, месяцы и годы:
    название месяца и год в голове открывают свои виды, стрелки по краям
    головы меняют месяц, год или десятилетие, а клавиатура ходит по сетке
    и выбирает дату.
42. `ColorPicker` — выбор цвета во всплывающем окне. **Готово
    (2026-12-12):** `ColorPicker` (`lib/src/color_picker.dart`) — поле, под
    которым открывается сетка цветов; палитра задаётся программой.
43. `SaveFileDialog` — открытие файла уже есть, сохранение — нет.
    **Готово (2026-12-12):** `Window.showSaveFileDialog` и `FileDialog.showSave`
    отдают путь сохранённого файла, имя файла по умолчанию (`defaultName`) и
    фильтры уходят в диалог системы (C ABI 18).
44. `AutoCompleteBox` — поле с подсказками: popup-окно со списком совпадений.
    **Готово (2026-12-12):** `AutoCompleteBox` (`lib/src/auto_complete_box.dart`)
    — поле, под которым открывается список подсказок, которые подходят под
    текст поля. Правило подбора задаёт программа (`match`), по умолчанию
    подсказка начинается с текста поля. Список показывает первые `visibleRows`
    подсказок, стрелки перебирают выбор, Enter берёт выбранную подсказку,
    Escape закрывает список, а фокус остаётся в поле, пока список открыт.

**Слой 5 — оформление и окна:**

45. `Tooltip` — всплывающая подсказка с задержкой. **Готово (2026-12-12):**
    подсказка принадлежит элементу: `Tooltip` (`lib/src/tooltip.dart`) приходит,
    когда указатель стоит на элементе дольше, чем `delay`, показывает карточку
    под элементом в своём слое окна (`Window.tooltipLayer`) и уходит вместе с
    указателем. Слой подсказок не перехватывает клики, поэтому содержимое под
    подсказкой остаётся живым.
46. `Card` / `Surface` — скруглённый контейнер с тенью. **Готово (2026-12-12):**
    `Surface` (`lib/src/surface.dart`) рисует круглое тело с заливкой, рамкой и
    полями вокруг содержимого, а `Card` — та же поверхность, что стоит над
    содержимым и отбрасывает тень.
47. `Badge`, `Chip` — мелкие метки. **Готово (2026-12-12):** `Badge`
    (`lib/src/badge.dart`) — значок со счётом, `Chip` — метка со знаком на конце,
    который забирает её.
48. `Dialog` и `MessageBox` — модальный диалог поверх окна: блокирует ввод под
    собой, возвращает результат, закрывается по Escape. Это не то же самое,
    что дочернее окно ОС: диалог живёт внутри окна. **Готово (2026-12-12):**
    `Dialog` (`lib/src/dialog.dart`) стоит в своём слое окна
    (`Window.dialogLayer`), закрывает собой всё, что под ним, и отдаёт ответ
    (`DialogResult`) через `Future`. `MessageBox` — готовый диалог с вопросом и
    кнопками ответов.
49. `MenuBar` — меню приложения с горячими клавишами (п. 8).
    **Готово (2026-12-11):** `MenuBar` и `MenuBarItem` (`lib/src/menu_bar.dart`) —
    полоса заголовков меню: заголовок открывает своё меню под собой в popup-слое
    окна, открытое меню одно, а у заголовка может быть своя горячая клавиша
    (`Alt+F`). Команды пунктов живут в реестре сочетаний программы
    (`Application.hotkeys`), поэтому горячая клавиша работает в каждом окне.
50. `StatusBar` — строка состояния внизу окна. **Готово (2026-12-12):**
    `StatusBar` (`lib/src/status_bar.dart`) держит сообщение и значок в начале,
    а сообщения стоят в стеке: `showMessage` кладёт сообщение сверху, а
    `popMessage` убирает верхнее и показывает то, что под ним.
    **Обновлено (2026-12-12):** у полосы есть часть в конце (`trailing`) — зум
    или счётчик.
51. `Toast` / `Notification` — короткое всплывающее уведомление в углу окна.
    **Готово (2026-12-08):** `Toast` и `ToastOverlay` (`lib/src/toast.dart`) — карточка-уведомление и слой, что показывает такие карточки над содержимым окна стопкой, с приоритетом тоста (`ToastPriority`, `lib/src/toast_priority.dart`). Рядом с ними сделан `Overlay` (`lib/src/overlay.dart`) — контейнер, что кладёт детей друг на друга, как `GtkOverlay`.
52. Дочерние окна приложения. **Готово (2026-12-12):** окно умеет иметь
    родителя: `Window.parent` — окно, которому оно принадлежит,
    `Window.isModal` — модальность, `Application.show` показывает окно в
    приложении и назначает ему родителя. Дочернее окно стоит над родителем и
    уходит вместе с ним (C ABI 17). **Обновлено (2026-12-12):** программа
    может не дать окну закрыться — `Window.onCloseRequested`, а `close()`
    говорит, закрылось ли окно.

**Слой 6 — редактор документа с разметкой:**

53. Модель документа: `Document`, `TextStyle`, `TextTag`, `TextMark`,
    `TextIter`, `DocumentBlock`, `TextEmbed`. **Готово (2026-12-12):** API
    спроектирован (`doc/editor.md`) и сделан (`lib/src/document.dart` и
    соседние файлы). Модель плоская: текст и таблицы диапазонов поверх него
    (подход Zed и CodeMirror), а не дерево узлов TipTap: каретка и выбор
    остаются смещениями, `TextBuffer` и стек отмены переиспользуются, а
    span'ы native-раскладки (ABI 15) ложатся на диапазоны напрямую. Цена —
    сдвиг диапазонов при правке; правила сдвига расписаны в §9 и в
    `doc/editor.md`.
54. Формат файла документа — JSON: `format`, `version`, `text`, `tags`,
    `ranges`, `blocks`, `embeds`, `marks`, `attributes`. **Готово
    (2026-12-12):** `DocumentFormat` (`lib/src/document_format.dart`) читает и
    пишет такой файл; неизвестный тип блока, неизвестный атрибут и неизвестное
    свойство вида сохраняются как есть.
55. Импорт и экспорт: `DocumentImporter`, `DocumentExporter`,
    `DocumentCodec`, `DocumentFormat` (каноничный JSON) и `DocumentBuilder` —
    импортёр пишет документ через builder и не считает смещения руками.
    Первые форматы: Markdown и HTML. **Готово (2026-12-12):** `DocumentCodec`
    (`lib/src/document_codec.dart`), `DocumentBuilder`
    (`lib/src/document_builder.dart`), `MarkdownCodec`
    (`lib/src/markdown_codec.dart`) и `HtmlCodec`
    (`lib/src/html_codec.dart`).
56. `TextView` — контрол документа: блоки, вид частей, каретка, выбор,
    прокрутка. **Готово (2026-12-12):** `TextView` (`lib/src/text_view.dart`)
    показывает блоки документа, ставит каретку, выбирает текст, печатает,
    отменяет и делит блок по Enter; команды правки — этап 71.
57. Правка и команды: теги, заголовки, списки, отмена вместе с разметкой.
    **Готово (2026-12-12):** `Document.toggleTag`, `setHeadingLevel`,
    `toggleQuote`, `toggleList`, `removeMarkup` и `isTagActive`; контрол
    держит те же команды и клавиши Ctrl+B, Ctrl+I, Ctrl+U, Ctrl+E,
    Ctrl+Shift+X, Ctrl+Alt+1…6, Ctrl+Shift+7 и Ctrl+Shift+8.
58. Объекты и медиа: эмбеды, виджеты программы, знак объекта в native-раскладке.
    **Готово (2026-12-12):** `Document.insertEmbedAt` кладёт объект в текст
    вместе со знаком, `removeEmbedAt` убирает и то и другое; контрол `TextView`
    рисует объект через `embedPainter` и даёт ему виджет программы через
    `embedBuilder`; раскладка знает места объектов (`TextLayoutPlaceholder`) и
    отдаёт их прямоугольники (`placeholderRects`). C ABI вырос до 16.
59. Подсветка синтаксиса: `SyntaxHighlighter`, `SyntaxRegistry`, производный
    слой, который не попадает в файл. **Готово (2026-12-12):**
    `SyntaxHighlighter` даёт вид частей текста, `SyntaxRegistry` держит
    подсветчики по имени языка, а контрол спрашивает реестр о подсветчике
    языка блока кода. Подсветка ложится под разметку документа и никогда не
    попадает в файл и в стек отмены.
60. Формат Word: импорт и экспорт `docx`. **Готово (2026-12-12):**
    `DocxCodec` читает и пишет файл Word: абзацы, заголовки, списки, цитаты,
    код, жирный, курсив, подчёркивание, зачёркивание, цвет текста, ссылки и
    картинки. Пакет файла — ZIP-архив, а части его — XML, поэтому набор
    читает и пишет и то и другое сам.

61. Вкладки редактора: закрытие страницы и новая страница. **Готово
    (2026-12-20):** у страницы `Tab` есть признак `isClosable`, а контрол
    рисует крестик в конце заголовка такой страницы: клик по крестику
    закрывает страницу и не выбирает её. Программа спрашивается заранее
    (`onCloseTab`), поэтому страница с несохранёнными изменениями может
    остаться. Кнопка новой страницы (`showNewTabButton`) стоит за заголовками
    и зовёт `onNewTab`.
62. Раскладка только видимой части текста. **Готово (2026-12-12):** `TextView`
    раскладывает только видимые строки, а остальные строки берут оценочную
    высоту — среднее измеренных строк того же образа (размер шрифта и
    семейство), а пока ни одна строка образа не измерена — высоту, которую
    даёт блок. Оценка учится один раз и держится, пока не сменятся ширина,
    шрифт, масштаб или направление текста; якорь первой видимой строки
    удерживает картинку, когда высоты становятся точными; раскладки дальних
    строк отпускаются. Документ в 50 000 строк открывается за 11 мс, смена
    масштаба занимает 3 мс, каретка в конец ставится за 0 мс. Раньше раскладка
    считалась на весь документ, и файл в несколько мегабайт открывался
    секундами. Раскладка стала построчной, а не поблочной: «Блокнот» держит
    весь текст в одном блоке.
63. Составление текста (IME) в `TextView`. **Готово (2026-12-20):** контрол
    обрабатывает `textEditing`: набираемый текст показывается в месте выбора и
    не трогает документ, клавиши во время композиции принадлежат раскладке, а
    окно кандидатов встаёт у каретки. Вид набираемого текста задают свойства
    `compositionColor` и `compositionUnderlineColor`.
64. Скорость отрисовки полупрозрачных заливок и анимаций. **Готово
    (2026-12-17):** вуаль диалога и анимированные тени рисуются по пикселям
    окна, а не через медленные пути Skia; пока открыт диалог, попап или
    подсказка, кадр красит область слоя, а не всё окно. Кадр с диалогом:
    150 мс → 18 мс, анимированная тень: 43 мс → 16 мс.
65. Скорость отрисовки текста и выделения. **Готово (2026-12-17):** текст одного
    цвета рисуется через маску покрытия глифов, а прямоугольники выделения
    привязаны к пикселям экрана. Прокрутка файла в 100 КБ с выделенным блоком:
    49–188 мс на кадр → 15–16 мс.
66. Прозрачность текста со спанами своего цвета. **Готово (2026-12-20):**
    раскладка текста держит маску покрытия глифов на каждый цвет — на цвет
    самого текста и на каждый цвет спанов, — и смешивает каждую маску с её
    цветом и прозрачностью слоя. Краска по диапазонам в этой сборке Skia не
    действует, поэтому абзац каждой маски собирается заново с погашенными
    частями чужих цветов. Прозрачность слоя приходит отдельным параметром
    `dui_text_layout_draw` (C ABI 21), а запасной путь Skia рисует её своим
    слоем.

67. Релиз 0.5.0 (собран 2026-12-25): версия пакета поднята до 0.5.0, в
    changelog появилась секция 0.5.0, а опубликованная секция 0.4.0 осталась
    как была. Native ABI вырос до 26, поэтому нужны пересобранные библиотеки
    для всех платформ — они собраны нативным заданием CI `51807958331`
    (Windows 4м11с, Linux 3м02с, macOS 3м03с), и все три библиотеки лежат в
    `build/dist/`. Дистрибуция `../duix-publish` пересобрана и проходит
    `dart pub publish --dry-run` без единого предупреждения (30 МБ после
    сжатия). Пакет опубликован на pub.dev: `dart pub publish --directory
    ../duix-publish` загрузил версию 0.5.0, и через несколько минут она
    появилась в списке версий пакета.
68. Шапка окна (сделано 2026-12-27, этапы 139–142): `HeaderBar` по образцу
    `Adw.HeaderBar` — три слота, истинное центрирование, свои кнопки окна,
    drag-регионы и окно без системной рамки. Native ABI вырос до 29, поэтому
    для следующего релиза нужны пересобранные библиотеки для всех платформ:
    Windows x64 собрана локально, macOS arm64 и Linux x64 — через CI. Осталось
    проверить на macOS и Linux: сторона кнопок окна, «светофоры» вместо плоских
    кнопок и hit-test на Wayland/X11.
69. Кнопки окна и углы окна (сделано 2026-12-27, этапы 143–145): кнопки окна
    стоят вплотную у края полосы (46×36), иконки чёткие и тёмные, заливки под
    курсором и при нажатии — по теме, у × — красный системы. Окно без
    системной рамки скругляет углы и рисует волосяную линию вокруг себя. Native
    ABI вырос до 30, поэтому библиотеки всех платформ нужно пересобрать заново
    (Windows x64 собрана локально). Осталось: скругление угла на macOS и Linux
    (SDL не умеет прозрачные окна там) и проверка заливки × под курсором руками.

**Рекомендуемый порядок:** слой 0 по частям (сначала шаблоны для любого
контрола и графика, потом popup-слой), затем слой 1 целиком — он даёт
работоспособный набор элементов ввода без новой подсистемы, — затем слой 2
(списки), затем 3 и 4. Слой 5 косметический. Самыми дорогими являются
`DataGrid` (слой 2) и `AutoCompleteBox` (слой 4), их стоит делать последними;
многострочный ввод (`TextArea`) полезнее остальных элементов слоя 1, потому
что без него не собрать ни одну форму.

**Что не нужно делать сейчас:** собственный CSS-движок вместо
`Style`/`DuiSetter`, анимации как отдельная подсистема (текущий
`value_precedence` уже различает слои local/binding/animation), собственный
диалект разметки вместо compositional API.

---

## 8. Протокол продолжения после перерыва

В начале новой сессии:

1. Прочитать `plan.md`.
2. Проверить последние записи журнала.
3. Выполнить:

   ```bash
   dart analyze
   dart test --exclude-tags clipboard
   python tools/bootstrap_native.py --check
   python tools/package.py --check-only
   ```

   `dart test --exclude-tags clipboard` — надёжный gate: четыре native
   clipboard-теста работают с реальным системным clipboard и падают, если буфер
   удерживает другой процесс. Полный `dart test` тоже проходит, когда clipboard
   свободен.

   `dart_test.yaml` задаёт `concurrency: 1`: native-тесты создают host, а host
   в процессе может быть только один (у SDL одна глобальная очередь событий),
   поэтому тестовые файлы идут последовательно. Флаг `--concurrency` в
   командной строке переопределяет это значение — вернуть параллельный прогон
   можно, но native-тесты тогда конфликтуют за host.

   `python tools/package.py --check-only` — проверка состава runtime-зависимостей
   библиотеки; она же ставит библиотеку через install-правила CMake.

4. Если менялся C++ или C ABI — пересобрать native:

   ```bash
   python tools/bootstrap_native.py
   ```

5. Выбрать только один пункт из «Ближайшие задачи».
6. Перед изменениями записать кратко, какой критерий готовности должен быть достигнут.

В конце сессии:

1. Запустить доступные проверки.
2. Отметить завершённые checkbox-ы.
3. Записать неработающее или непроверенное явно.
4. Обновить «Ближайшие задачи».
5. Добавить запись в журнал: что сделано, что проверено, что следующее.
6. Не оставлять следующий шаг только в переписке — перенести его в этот файл.

---

## 9. Редактор документа с разметкой

Задача: дать набору редактор документа — с разметкой, блоками, объектами и
подсветкой синтаксиса — в духе Zed, CodeMirror и TipTap, но с подходом GTK
(`TextView`, `TextBuffer`, `TextTag`, `TextIter`, `TextMark`) и с простым,
понятным и расширяемым форматом файла, чтобы импорт и экспорт из md, html и
docx писались легко. Порядок работ: сначала API, потом реализация.

Полный проект — `doc/editor.md` (на английском, как все страницы `doc/`).
Здесь — решения, их причины и порядок этапов.

**Модель — плоский текст и таблицы диапазонов.** Текст документа — одна
строка, а всё остальное лежит на ней диапазонами: блок, кусок разметки,
объект, закладка. Не дерево узлов, как в TipTap. Причины: `TextBuffer`
набора уже даёт плоский текст, выбор и стек отмены; раскладка native уже
умеет span'ы (ABI 15), и диапазон документа ложится на span напрямую;
каретка и выбор остаются смещениями, а undo остаётся стеком записей. Цена —
при каждой правке текста все диапазоны сдвигаются; правила сдвига
расписаны в `doc/editor.md`, и это единственное место, где живёт эта
сложность.

**Слои модели.** Хранимые: текст, блоки, диапазоны тегов, эмбеды, метки —
они попадают в файл и в стек отмены. Производные: подсветка синтаксиса,
совпадения поиска, оглавление — они считаются и выбрасываются, в файл не
попадают.

**Состав модели.** `Document` владеет `TextBuffer`, `TextTagTable`,
`TextMarkTable`, списками блоков и эмбедов. `TextStyle` — вид части текста
(свойства nullable: «ничем» значит «как вокруг»), `TextTag` — именованный
вид, `TextStyleRange` — диапазон с тегом или своим видом, `TextMark` —
именованный якорь с гравитацией, `TextIter` — неизменяемое место в
документе, `DocumentBlock` — блок с типом, атрибутами и детьми, `TextEmbed` —
объект в тексте: он занимает знак объекта (U+FFFC), чтобы длины текста и
диапазонов оставались верными.

**Одна правка в `TextBuffer`.** Нужен слушатель изменения с местом правки,
текстом, который ушёл и который пришёл, и видом изменения (applied, undone,
redone): иначе диапазоны не сдвинутся, а отмена разметки не восстановит их.
Это единственная правка существующего буфера, и она полезна любой программе,
которая следит за текстом поля.

**Формат файла — JSON.** `format`, `version`, `text`, `tags`, `ranges`,
`blocks`, `embeds`, `marks`, `attributes`. Диапазоны — смещения в тексте,
цвета — `#RRGGBB` или `#AARRGGBB`. Неизвестные типы блоков, имена тегов,
типы эмбедов и неизвестные атрибуты сохраняются как есть: формат не теряет
то, чего не знает.

**Импорт и экспорт.** `DocumentImporter` (`format`, `canRead`, `read`),
`DocumentExporter` (`format`, `write`), `DocumentCodec` — оба сразу,
`DocumentFormat` — каноничный JSON. `DocumentBuilder` (`write`,
`openBlock`, `closeBlock`, `pushTag`, `popTag`, `insertEmbed`, `build`) —
импортёр пишет документ через builder и не считает смещения руками: именно
это делает импорт из md и html дешёвым. Форматы: md и html (этап 69), docx
(этап 74).

**Контрол.** `TextView` показывает документ: блок — абзац раскладки, диапазоны
документа — span'ы, атрибуты блока — поля, отступ и фон. Выбор и каретка —
выбор и каретка буфера документа, клавиши работают как в `TextBox`.

**Подсветка синтаксиса.** `SyntaxHighlighter` (`language`, `highlight`) и
`SyntaxRegistry`; результат — производный слой поверх разметки документа, в
файл он не попадает.

**Этапы.**

| Этап | Что входит |
|---|---|
| 68 | модель: `Document`, `TextStyle`, теги, метки, iter, блоки, эмбеды, сдвиг диапазонов, отмена разметки |
| 69 | формат файла, `DocumentBuilder`, импорт и экспорт md и html |
| 70 | `TextView`: блоки, вид частей, каретка, выбор, прокрутка |
| 71 | правка и команды: теги, заголовки, списки |
| 72 | объекты и медиа: эмбеды, виджеты, знак объекта в native (C ABI 16) |
| 73 | подсветка синтаксиса: `SyntaxHighlighter`, `SyntaxRegistry` |
| 74 | формат Word: импорт и экспорт `docx` |

**Риски и открытые вопросы.**

- Сдвиг диапазонов — главная цена плоской модели. Правила написаны, но их
  надо закрыть тестами на всех формах пересечения правки и диапазона.
- Отмена разметки делит стек с текстом: запись о разметке должна попасть в
  тот же `UndoStack`, иначе порядок отмены разойдётся.
- Знак объекта в раскладке требует placeholder в native (SkParagraph
  `addPlaceholder`) — это C ABI 16 и пересборка библиотек всех платформ.
  Сделано (этап 72): `addPlaceholder` ставит коробку объекта на место знака,
  а `dui_text_layout_placeholder_rects` отдаёт прямоугольники коробок.
- Производительность: диапазонов на большом документе много, а сдвиг
  линеен по их числу. Возможно, позже понадобится дерево отрезков.

---

## 10. Журнал работ

### 2026-12-30 — этап 169: диалог следует за размером окна и меняет форму

**Что было.** Пользователь прислал замечание: «При открытом диалоге и ресайзе
окна до маленьких размеров диалог должен превращаться в bottom shit и наоборот».
Диалог был задуман как карточка в центре окна, а шторка появилась только в
этапе 167 как отдельный режим.

**Что выяснено.**

- Форму диалога решал сам диалог: `Dialog.presentation` был и запросом программы,
  и результатом решения слоя. Слой записывал решение в то же свойство, поэтому
  запрос программы затирался первым же измерением, а решение нельзя было ни
  прочитать, ни отличить от просьбы.
- Решение считалось по размеру диалога в его текущей форме. Высота карточки и
  высота шторки разные (у шторки сверху ещё место под хендл), а текст переносится
  по 440 px в карточке и по ширине окна в шторке, поэтому решение могло «скакать»
  между формами от одного измерения к другому.
- Ширина карточки не была зажата `minWidth`/`maxWidth` при измерении по форме:
  порог по ширине выходил 154 px вместо 352 px.

**Что сделано.**

- Этап 169, `lib/src/dialog.dart`: `Dialog.presentation` — только запрос программы
  (`auto`/`dialog`/`bottomSheet`), а новое `Dialog.resolvedPresentation` — реальная
  форма, которую выбрал слой окна; `Dialog.isSheet` смотрит на неё.
- Этап 169, `lib/src/dialog.dart`: `Dialog.measureCard` — размер карточки; решение
  слоя (`DialogLayer._presentationFor`) считается по карточке, а не по текущей
  форме диалога, поэтому форма не «скачет» от измерения к измерению.
- Этап 169, `lib/src/dialog.dart`: измерение разделено по формам (`_measureShape`),
  отступы формы — `_paddingOf(bool sheet)`; слой пересчитывает форму на каждом
  измерении и перемеряет диалог при её смене, поэтому диалог следует за ресайзом
  окна в обе стороны.
- Тесты: `test/dialog_test.dart` — «the dialog follows the window when it changes
  its size» (800×600 → карточка, 320×600 → шторка, обратно → карточка),
  «the dialog follows the height of the window» (800×150 → шторка),
  «the shape of the dialog does not change from one measure to another»;
  `test/squircle_test.dart` — чтение `resolvedPresentation`.

**Проверка.** `dart format` — 408 файлов, 0 изменений; `dart analyze` — без
замечаний; `dart test` — 2006 прошли, 3 пропущены, 0 падений. Живая проверка на
окне SDL: в окне 700×460 диалог стоит карточкой в центре (Cancel слева, No и Yes
справа, Yes — акцентная кнопка); при сжатии окна до 320×400 тот же открытый
диалог превращается в шторку во всю ширину окна с хендлом сверху и кнопками в
стек, при расширении окна обратно до 700×460 шторка снова становится карточкой.
macOS и Linux на этой машине проверить нельзя.

### 2026-12-28 — этап 168: текст не выходит за границы своего виджета

**Что было.** Пользователь прислал скриншот окна «Блокнота» в узком окне и
замечание: «Текст не должен уезжать за границы виджета. Если он не помещается —
тогда clip или ellipsize».

**Что выяснено.**

- Окно на скриншоте — около 323 логических пикселей (снимок снят в масштабе 2):
  в таком окне не помещаются ни меню, ни кнопки форматирования, ни кнопки окна.
- Текст вылезал за границы в трёх местах:
  - шапка окна: слот с кнопками форматирования (`end`) вставал прямо на меню
    (`start`), потому что `endLeft = right - endWidth` не проверял, что слот
    помещается в шапку;
  - строка состояния: сообщение («Ln 1, Col 1») получало несколько пикселей,
    переносилось в столбик по одной букве, а блок текста центрировался по
    вертикали и выходил вверх над полосой;
  - панель (`StackPanel`) и часть строки состояния в её конце: содержимое, не
    помещавшееся, выходило за края панели и окна.
- Многоточие в тулките уже было (`ellipsize`, `Ellipsize`), но однострочные
  тексты — заголовок меню и сообщение строки состояния — его не использовали.

**Что сделано.**

- Этап 168, `lib/src/text_rendering.dart`: `TextRendering.drawTextInside` — текст
  рисуется внутри границ контрола, и текст, который не помещается, обрезается
  краем контрола.
- Этап 168, `lib/src/label.dart`, `status_bar.dart`, `menu_bar.dart`,
  `hyperlink.dart`, `selectable_label.dart`, `badge.dart`, `tooltip.dart`,
  `rich_text.dart`: текст этих контролов не выходит за их границы.
- Этап 168, `lib/src/status_bar.dart`: сообщение строки состояния — одна строка
  с многоточием (`Ellipsize.end`); когда для него нет места, сообщение не
  рисуется вовсе, а часть в конце полосы берёт только её ширину.
- Этап 168, `lib/src/menu_bar.dart`: заголовок меню — одна строка с многоточием;
  панель меню укладывает заголовки в свою ширину: последний, который не
  помещается, берёт оставшееся место, остальные не получают места.
- Этап 168, `lib/src/header_bar.dart`: слоты шапки не наезжают друг на друга —
  слот в конце сохраняет своё место у края, слот в начале берёт оставшуюся
  ширину и обрезается.
- Этап 168, `lib/src/stack_panel.dart`: содержимое панели не выходит за её края —
  ребёнок, который не помещается, берёт оставшееся место, а следующие не
  получают места.
- Этап 168, `example/native_notepad.dart`: подписи строки состояния режутся
  многоточием.
- Тесты: `test/label_layout_test.dart` (текст метки не выходит за метку),
  `test/status_bar_test.dart` (сообщение режется многоточием, часть в конце
  полосы не выходит за неё), `test/menu_bar_test.dart` (заголовок режется
  многоточием, панель режет заголовки), `test/header_bar_test.dart` (слоты не
  стоят друг на друге), новый `test/stack_panel_test.dart` (содержимое панели не
  выходит за неё).

**Проверка.** `dart analyze` — без замечаний; `dart test` — 2003 прошли,
3 пропущены, 0 падений. Снимок живого окна в этом прогоне снять не удалось:
сеанс Windows заблокирован (на экране экран блокировки), и захват окна SDL на
заблокированном сеансе не отвечает. Геометрия проверена пробами: в окне
323 px меню шапки обрезается до 7 px, кнопки форматирования стоят у края и не
наезжают на меню; в строке состояния сообщение не выходит за полосу, а часть в
конце полосы не выходит за окно.

### 2026-12-28 — этап 167: адаптивный диалог — шторка в узком и низком окне

**Что было.** Пользователь описал адаптивный паттерн `Adw.Dialog` →
`BottomSheet`: пороги переключения (окно уже, чем диалог плюс 32; окно ниже,
чем диалог плюс 64), геометрия двух режимов (карточка по центру 320–440 px со
скруглением 14 px; шторка во всю ширину окна со скруглением только сверху 16 px,
с бликом по верхнему краю, тенью вверх `offsetY −6 / blur 24` и хендлом
36 × 4 px), а также перестроение кнопок в вертикальный стек при ширине
меньше 360 px.

**Что выяснено.**

- Форму диалога знает только слой окна: он видит размер окна, а сам диалог —
  нет. Поэтому слой решает и говорит диалогу, какой у него вид, а программа
  может назвать вид сама.
- Порог по ширине считается от ширины, которой хочет диалог. Текст диалога не
  должен вылезать за карточку, поэтому диалог измеряется с ограничением
  `maxWidth` (440), и порог равен этой ширине плюс 32: 352 px для короткого
  вопроса и 472 px для длинного.
- Радиусы углов в тулките описываются одним числом, а у шторки верхние углы
  круглые, а нижние прямые: шторка рисуется путём (`Path`), а не
  `drawRoundedRect`.
- Сетка радиусов темы — 0/4/8/12/16/24, и 14 px в ней нет, поэтому карточка
  сохраняет свой радиус 12 px, а у шторки верхние углы круглые на 16 px, как
  и просили.

**Что сделано.**

- Этап 167, `lib/src/dialog.dart`: `enum DialogPresentation { auto, dialog,
  bottomSheet }` и свойство `Dialog.presentation`; по умолчанию `auto`, и
  форму выбирает слой окна.
- Этап 167, `lib/src/dialog.dart`: у диалога появились `minWidth` (320) и
  `maxWidth` (440) — текст переносится по самой широкой ширине, и карточка
  держит форму в любом окне.
- Этап 167, `lib/src/dialog.dart`: `DialogLayer` выбирает форму по двум
  порогам (`dialogMargin` 32 и `dialogVerticalMargin` 64) и кладёт шторку по
  нижнему краю окна на всю его ширину.
- Этап 167, `lib/src/dialog.dart`: шторка рисуется путём с круглыми верхними
  углами (16 px), с бликом по верхнему краю, с тенью вверх (смещение −6,
  размытие 24) и с хендлом 36 × 4 px по центру верхнего края; над хендлом
  появляется место в поле сверху.
- Этап 167, `lib/src/dialog.dart`: кнопки шторки, когда она уже 360 px, встают
  в стек, и каждая кнопка стека занимает всю ширину шторки.
- Этап 167, `lib/src/tactile_theme.dart`: тема красит шторку — радиус верхних
  углов 16, цвет хендла (приглушённый текст на 35 процентов) и тень
  поповера.
- Этап 167, `lib/src/dialog.dart`: шторку можно перетащить за хендл — пресс по
  хендлу (с запасом `sheetGrabPadding` 10 px вокруг него) берёт шторку, шторка
  едет вниз за рукой, а по отпусканию либо возвращается на место, либо, если
  прошла больше `sheetDismissDistance` (64 px) или четверти своей высоты,
  уходит из окна, и диалог закрывается без ответа (`DialogResult.close`).
  Возврат и уход занимают `sheetAnimationDuration` (180 мс).
- Тесты: `test/dialog_test.dart` — шесть новых проверок: узкое окно даёт
  шторку, низкое окно даёт шторку, кнопки узкой шторки встают в стек, кнопки
  широкой шторки остаются в ряду, программа может назвать форму диалога, а
  окно достаточного размера оставляет карточку по центру.
- Тесты: `test/dialog_test.dart` — ещё пять проверок: хендл берёт шторку,
  шторка возвращается на место, шторка уходит из окна, пресс по кнопке шторки
  не тянет её, а шторка рисуется ниже, пока её тянут.
- Тесты: `test/squircle_test.dart` — проверка карточки перенесена в просторное
  окно (в узком окне диалог становится шторкой и рисуется путём, а не
  squircle-прямоугольником), а для шторки добавлена своя проверка формы.

**Проверка.** `dart analyze` — без замечаний; `dart test` — 1989 прошли,
3 пропущены, 4 упали (тесты буфера обмена в `test/native_abi_test.dart`: буфер
не открывается — те же четыре теста падают и на чистом `HEAD`, это среда, а не
изменения). Живое окно: в окне 340 px шторка занимает всю ширину, кнопки стоят
стеком (Cancel, No красным, Yes синей кнопкой), хендл и скругление только
сверху; в окне 800 × 180 шторка широкая, кнопки стоят в ряду; в окне 800 × 300
остаётся карточка по центру.

**Живая проверка перетаскивания.** Нативное окно 340 × 600 с шторкой: проба
берёт шторку за хендл и ведёт её вниз — смещение шторки 70 px
(«The sheet is held at 70.0 pixels»), а тест рисует шторку ниже: путь шторки
смещается ровно на путь руки. Снимок окна в этом прогоне снять не удалось —
сеанс Windows заблокирован (на экране экран блокировки), и захват окна SDL на
заблокированном сеансе не отвечает.

### 2026-12-28 — этап 166: полировка диалога — иерархия кнопок, типографика заголовка и затемнение окна

**Что было.** Пользователь прислал скриншот окна «Блокнота» с открытым
модальным диалогом и три замечания к нему: (1) все три кнопки (Yes / No /
Cancel) одинаковые белые, и непонятно, какое действие главное, а какое
отменяет закрытие; (2) заголовок «Notepad» набран тем же размером и
начертанием, что и текст вопроса; (3) нужно, чтобы затемнение накрывало и
`HeaderBar` (чтобы нельзя было нажать File → New поверх модального диалога) и
при этом кнопки самого окна (— □ ×) оставались интерактивными.

**Что выяснено.**

- Затемнение в окне уже было, но слабее нужного: чёрный на 20 процентов
  (`0x33000000`). Оно накрывало всё окно вместе с шапкой, и это подтвердили
  пиксели снимка пользователя (холст `#CCCCCC`).
- Кнопки окна были мертвы: модальный слой глотал все клики вне диалога, и
  кнопки шапки (они рисуются самим `HeaderBar`) не получали ничего.
- Отступы диалога были одними и теми же для всех частей (12 px), а размер и
  вес заголовка задавались свойством, которое никогда не доходило до метки:
  `_titleLabel` создавалась без `fontSize`, поэтому заголовок и текст вопроса
  были одного размера.
- Тема ограничивает отступы сеткой 4/8/12/16/24/32 (`ThemeScale`), и значение
  вне сетки роняет assertion в debug-сборке. Поэтому 6 и 20 px из замечания
  взяты ближайшими шагами сетки: 8 px от заголовка до текста и 24 px от текста
  до кнопок.

**Что сделано.**

- Этап 166, `lib/src/dialog.dart`: у диалога появились `titleFontWeight` (600),
  `titleGap` (8), `actionsGap` (24) и `groupGap` (24) вместо одного `gap`;
  заголовок получает размер 16 px и вес 600 и стоит в 8 px над текстом.
- Этап 166, `lib/src/dialog.dart`: у диалога есть две группы кнопок —
  `buttons` (ответы, у края строки; последняя кнопка стоит в самом конце) и
  `leadingButtons` (кнопки, которые стоят отдельно, в начале строки; между
  группами `groupGap`).
- Этап 166, `lib/src/dialog.dart`: `MessageBox` сам строит иерархию: `cancel`
  уходит в отдельную группу слева, `yes`/`ok` становятся кнопкой по умолчанию
  (`isDefault`) и стоят последними справа, `no` получает класс CSS
  `destructive` и красный текст.
- Этап 166, `lib/src/button.dart`, `lib/src/tactile_theme.dart`: класс CSS
  `destructive`, цвет `destructive` в палитре (тёмно-красный в светлой теме и
  светло-красный в тёмной) и правило CSS, что красит им текст и значок.
- Этап 166, `lib/src/ui_element.dart`, `lib/src/header_bar.dart`,
  `lib/src/window.dart`: новое свойство `UIElement.isLiveUnderModal`;
  кнопки окна в `HeaderBar` отвечают на него `true`, и окно отдаёт им клики,
  которые модальный слой забрал себе.
- Этап 166, `lib/src/dialog.dart`: затемнение поднято до чёрного на 25
  процентов (`0x40000000`).
- Тесты: `test/dialog_test.dart` — новые проверки порядка кнопок, кнопки по
  умолчанию, деструктивного класса, типографики заголовка, отступов, цвета
  затемнения и того, что кнопки окна остаются живыми под диалогом.

**Проверка.** `dart analyze` — без замечаний; `dart test` — 1982 прошли,
3 пропущены, 0 падений; `dart run example/native_notepad.dart --smoke` —
«the tabs, the styles, the scroll and the file work». Живое окно: заголовок
полужирный и крупнее текста, Cancel слева, No красным, Yes синей кнопкой
справа, шапка окна под затемнением, а кнопка закрытия окна работает под
модальным диалогом.

### 2026-12-28 — этапы 163–165: четыре правки витрины по замечаниям — цвет выбранного элемента, ширина контролов, контраст акцента, подвал

**Что было.** Пользователь прислал четыре замечания к экрану-витрине
`example/split_showcase.dart` по скриншотам тёмной темы: (1) текст выбранного
элемента в выпадающем списке («Squircle (0.6)») рисуется чёрным на
тёмно-сером фоне, хотя стрелка белая; (2) поле «Window Title» растянуто почти
на половину карточки, а выпадающий список узкий — правые контролы в одной
карточке разнокалиберны; (3) белый текст на бирюзовой кнопке «Apply Now» в
тёмной теме читается мягко — просили автоматическую проверку контраста или
ограничение светлоты заливки кнопки до L = 0.56; (4) подвал справа лежит без
разделителя, а кнопка переключения темы в углу сайдбара нарисована
полноценной кнопкой с рамкой и тенью.

**Что выяснено.**

- Элемент, который показывает выбранный элемент `ComboBox`, не был среди детей
  контрола: тема окна до него не доходила, и текст оставался чёрным. Он
  добавлен в `logicalChildren` — тема достаёт до него и обновляет его при смене
  темы.
- Плашку у кнопки рисовал не фон, а градиент `look`: `background: transparent`
  в CSS её не убирал. Добавлен `ControlLook.withoutGradient()`, и
  `Button.resolvedLook` снимает градиент у всех вариантов, кроме `solid`.
- Контраст белого на бирюзовом акценте (H ≈ 180) в тёмной теме был
  2.31–2.57. Заливка кнопки опущена до L 0.560/0.500 (hover 0.585, pressed
  0.455), а цвет текста на акценте теперь выбирается по контрасту: белый, а
  если он не дотягивает до 3.0 — почти чёрный `oklch(0.15, 0.02, hue)`. В
  светлой теме тот же бирюзовый оттенок даёт тёмный текст: белый там 2.88.
- Хайрлайн темы был белым на 8 процентов: на снимке окна линия подвала почти
  не читалась. Поднят до 12 процентов — столько же, сколько `@borders` в
  Adwaita.
- Линии подвалов стояли на разной высоте (у сайдбара было вертикальное поле
  8, у контента 12), поэтому единой полосы не получалось. После выравнивания
  полей обе линии встали на один уровень и идут через всё окно.

**Что сделано.**

- Этап 163, `lib/src/combo_box.dart`: переопределён `logicalChildren` — элемент
  выбранного элемента добавлен в детей контрола. Регресс-тест в
  `test/combo_box_test.dart` («the chosen item takes the color of the theme»)
  падал до правки (цвет был чёрный) и проходит после неё.
- Этап 164, `lib/src/color_space.dart`: `relativeLuminance(color)` и
  `contrastRatio(first, second)` — формула WCAG; экспорт в `lib/dui.dart`.
- Этап 164, `lib/src/control_look.dart` и `lib/src/button.dart`:
  `ControlLook.withoutGradient()`; `Button.resolvedLook` снимает градиент у
  вариантов, которые не `solid`.
- Этап 164, `lib/src/tactile_theme.dart`: правило CSS `button.variant-minimal`
  (прозрачная заливка, нулевая рамка, прозрачная тень, мягкий hover
  `palette.hover` и удвоенная альфа при нажатии); заливка кнопки по умолчанию
  в тёмной теме ограничена светлотой; `_onAccentFor`, `_worstContrast` и порог
  `_minTextContrast = 3.0`; хайрлайн 8 → 12 процентов в обеих палитрах.
- Этап 165, `example/split_showcase.dart`: `_controlWidth = 240` для правых
  контролов карточки; оба подвала с вертикальным полем 12; кнопки `[☰]` и
  переключения темы — `ButtonVariant.minimal`.
- Тесты: `test/tactile_theme_test.dart` — три новых теста (контраст белого на
  заливке для всех оттенков, выбор цвета текста на акценте, призрачная кнопка
  без заливки и рамки); утверждения о хайрлайне обновлены в
  `tactile_theme_test.dart`, `header_bar_test.dart` и
  `navigation_split_view_test.dart`.

**Проверка.** `dart format` — 407 файлов; `dart analyze` — без замечаний;
`dart test` — 1977 прошли, 3 пропущены, 0 падений. Живое окно в тёмной и
светлой темах: текст выбранного элемента белый, левые края полей совпадают,
подвал отделён линией через всё окно, кнопки-знаки без плашек.

### 2026-12-28 — этапы 159–162: экран-витрина «Tactile Inspector», палитра по оттенку и три бага, найденных на живом окне

**Что было.** Пользователь попросил собрать в тулките комплексный двухколоночный
экран (мотив «System Settings / Tactile Inspector»), где одновременно работают
`NavigationSplitView`, разделённый `HeaderBar`, `TreeView`, форма с инпутами и
свитчами и оверлей палитры команд (Ctrl+K), — и проверить его в тёмной теме
(`tactile-dark`), где главная опасность — слияние слоёв или слишком резкие
белые рамки. Три архитектурных правила: единый разделённый `HeaderBar` (две
независимые шапки одной высоты 40 px), контраст поверхностей в тёмной теме
(глубина через ступеньки светлоты L в OKLCH + тонкий верхний блик) и
интерактивный разделитель `SplitResizer` (зона захвата 6 px, курсор
`resizeLeftRight`, подсветка акцентом через 120 мс, ширины сайдбара
180/230/320).

**Что выяснено.**

- Палитра темы была задана готовыми числами, поэтому серый не мог носить оттенок
  акцента. Перевод палитры на OKLCH (`lib/src/color_space.dart`) дал ступени
  светлоты с хроматической окраской 0.012 и позволил перекрашивать тему по
  оттенку акцента без пересборки дерева виджетов.
- Три бага нашлись только на живом окне, тесты их не видели:
  1. `parseSvg` давал NaN в путях дуг, когда радиусы дуги меньше расстояния
     между её концами: радиусы увеличиваются до нужного размера, и частное под
     корнем округлялось чуть ниже нуля, а корень из отрицательного числа — не
     число. Иконка `sun` (и `magnifying-glass`) превращалась в пустую плашку:
     путь с NaN не рисуется живым рендерером.
  2. `ElementChildrenList` унаследовал `remove` от `ListBase`, а тот сдвигает
     последний элемент списка на место удалённого через `[]=`, который зовёт
     `_prepareChild` — а элемент ещё принадлежит панели. Любое `children.remove`
     элемента, который не последний, падал с «The element already belongs to
     another parent».
  3. `HeaderBar` не умел отпускать виджет, который уходит в другой слот или в
     другую шапку: переезд кнопки `[☰]` из `sidebarHeader` в `contentHeader`
     ронял приложение.

**Что сделано.**

- Этап 159, `lib/src/color_space.dart`: `final class Oklch` и функция
  `oklch(lightness, chroma, hue, {alpha})` — перевод OKLCH → OKLab → линейный
  sRGB → гамма. Экспорт в `lib/dui.dart`.
- Этап 159, `lib/src/tactile_theme.dart`: палитра `TactilePalette` получила поля
  `sidebar` и `cardHighlight` (required — публичный API тулкита меняется);
  `TactilePalette.light`/`.dark` стали `static final`, добавлены
  `lightForHue(hue)`, `darkForHue(hue)`, `defaultHue = 255` и функция
  `tactileThemeWithHue({required bool isDark, required double hue})`. Тёмная
  палитра (hue 255): `surfaceBase 0xFF0E1217`, `sidebar 0xFF080C11`,
  `surfaceElevated 0xFF161A1F`, `surfaceInteractive 0xFF1E2329`, акцент
  `0xFF589CF0`. Блик карточки — существующим механизмом
  `ControlLook.highlightWidth/highlightColor` (`0x24FFFFFF` в тёмной теме).
- Этап 159, `lib/src/split_view_base.dart`, `lib/src/split_handle.dart`,
  `lib/src/navigation_split_view.dart`: у разделителя появились `handleWidth`
  (6), `handleHoverColor` и `handleHoverDelay` (120 мс) — задержка и таймер живут
  в `SplitHandle`; ширина сайдбара по умолчанию 240 → 230. `SplitHandle.defaultWidth`
  остался 8: своё значение у `Splitter`.
- Этап 160, `lib/src/command_palette.dart`: контрол `CommandPalette` (ширина 560,
  список 320, отступ сверху 72) с нечётким поиском по подпоследовательности
  букв, выбором стрелками и Enter, закрытием по Escape и клику вне карточки;
  `CommandPaletteItem` (title, category, hotkey, command). Экспорт в
  `lib/dui.dart`, стиль — в теме.
- Этап 161, `example/split_showcase.dart`: экран-витрина — сайдбар с деревом и
  подвалом, две шапки по 40 px, карточки со слайдером Accent Hue, свитчами,
  полем и выпадающим списком, палитра команд в `Overlay` поверх всего, Ctrl+K
  и Ctrl+B в `HotkeyRegistry`.
- Этап 162, `lib/src/svg.dart`: корень из отрицательного числа заменён на
  `math.max(0.0, …)`. Теперь все 1512 иконок набора — пути из конечных чисел.
- Этап 162, `lib/src/panel.dart`: `ElementChildrenList.remove` переопределён —
  элемент уходит из списка вместе со своим родителем.
- Этап 162, `lib/src/header_bar.dart`: слот `start`/`end` умеет переносить
  виджет между шапками: виджет, который приходит в слот, сначала оставляет
  прежнее место (`_forget` + `removeChild`).
- Этап 162, `lib/src/overlay.dart`: главный ребёнок хранится в отдельном поле
  `_child` — прежний сеттер `child` затирал первый элемент списка, и оверлей
  исчезал.
- Этап 162, документация: `doc/controls.md` (палитра команд, разделитель,
  перенос виджета между шапками), `doc/themes.md` (слои тёмной темы и OKLCH),
  `doc/app.md` (двухколоночный экран).

**Что проверено.**

- Гейт: `dart format` — 407 файлов, 0 изменений; `dart analyze` — «No issues
  found!»; `dart test` — 1973 теста проходят, 3 пропущены.
- Тесты: `test/color_space_test.dart` (новый), `test/command_palette_test.dart`
  (новый), `test/svg_test.dart` (дуга с малыми радиусами и проверка всех
  иконок набора), `test/header_bar_test.dart` (перенос виджета между шапками),
  `test/tactile_theme_test.dart`, `test/navigation_split_view_test.dart`.
- Визуальная проверка живой окна фоновой доставкой (`computer_app_state` +
  `computer_zoom`): все 4 контрольные точки подтверждены — слайдер Accent Hue
  перекрашивает тему в реальном времени (клик по треку менял акцент на
  янтарный и обратно на синий по Reset), верхний блик карточки виден, внутренние
  разделители строк тихие, сайдбар темнее холста и линия SplitView читается
  мягко, кнопка `[☰]` переезжает в начало `contentHeader` и возвращается вместе
  с сайдбаром.

**Что не проверено.**

- macOS и Linux проверить на этой машине нельзя.
- Наведение мыши на разделитель в живом окне не проверено (фоновая доставка не
  умеет hover по SDL-окну); задержка 120 мс и подсветка акцентом покрыты тестом
  `test/navigation_split_view_test.dart`.

---

### 2026-12-28 — этап 158: скруглённая плашка пункта меню и зазор до меню

**Что было.** Пользователь прислал референс (macOS Sonoma, Linear, Safari) и
описание: пункт меню (View) должен быть не прямоугольником во всю высоту
HeaderBar, а скруглённой плашкой с радиусом 6px и вертикальным отступом 4px
от краёв полосы меню; выпадающее меню должно открываться на 4px ниже границы
HeaderBar, чтобы между плашкой и меню была «воздушная» прослойка и два
скругления (6px у плашки и 10–12px у меню) рифмовались.

**Что выяснено.** Геометрия замерена пробой (`tool/probe_menu_geometry.dart`,
удалена): HeaderBar занимает 0…36, полоса меню и её пункты — 4…30.2 (пункт
центрирован в полосе и ниже её не стоит). Меню открывалось по нижней границе
пункта, то есть на 5.8px *выше* нижней границы HeaderBar, и накрывало её
вместе с hairline. Пункт меню не знал, где кончается полоса, поэтому и
плашка, и меню считались от его собственных границ.

**Что сделано.**

- Этап 158, `lib/src/menu_bar.dart`: у `MenuBarItem` появились свойства
  `highlightCornerRadiusProperty` (радиус углов плашки, по умолчанию 0),
  `highlightInsetProperty` (отступ плашки внутри полосы) и
  `popupGapProperty` (зазор между полосой и меню). Пункт находит полосу, в
  которой он стоит, по родителям (`HeaderBar`), и считает и плашку, и меню от
  её границ; бар, который стоит не в полосе, считает всё от своих границ.
  Плашка рисуется скруглённым прямоугольником, если тема назвала радиус.
- Этап 158, `lib/src/tactile_theme.dart`: тема даёт пункту меню радиус 6,
  отступ 4 по вертикали и зазор 4 до меню.
- Этап 158, документация: `doc/controls.md` (свойства пункта меню),
  `doc/themes.md` (раздел о хроме приложения).

**Что проверено.**

- Тест `test/menu_bar_test.dart`: плашка пункта — скруглённая (радиус 6) и
  стоит на 4px ниже верхнего края и на 4px выше нижнего края полосы; меню
  открывается на 4px ниже полосы и выровнено по левому краю пункта; бар вне
  полосы открывает меню под своим пунктом.
- Проба геометрии: меню открывается на y = 40 при нижней границе полосы 36,
  то есть зазор ровно 4px.
- Визуальная проверка «Блокнота» фоновой доставкой: клик по View открывает
  меню, плашка View — скруглённая, между плашкой и меню видна серая
  прослойка хрома.
- Гейт: `dart format` — 407 файлов, 0 изменений; `dart analyze` — «No issues
  found!»; `dart test` — 1952 теста проходят, 3 пропущены.

**Что не проверено.**

- Цвет плашки остался тем, что называла тема (`palette.selection` — акцент на
  18%), а в референсе он заметно плотнее. Пользователь про цвет не писал, но
  если нужна плотная голубая плашка, это одно свойство темы.
- macOS и Linux проверить на этой машине нельзя.

---

### 2026-12-28 — этапы 155–157: мелкие правки хрома «Блокнота»

**Что было.** После этапов 151–154 пользователь посмотрел на пример «Блокнот» и
назвал три мелкие детали его вида.

1. Разделитель в левой части HeaderBar (File / Edit / Format / View / Help):
   под Format, View и Help тонкая серая полоска `hairlineDivider` видна, а под
   File и Edit её либо нет, либо она прерывается до текста «Untitled ×».
   Просьба: сделать 1px линию `hairlineDivider` сплошной на всю ширину окна
   (x: 0 → windowWidth) прямо по нижней границе HeaderBar (y: headerBarHeight),
   чтобы открытое белое меню Format аккуратно перекрывало её сверху.
2. Разделитель между тулбаром (B I U S) и системной кнопкой сворачивания:
   кнопка зачеркивания S и системная кнопка стоят в одном ритме без границы.
   Просьба: тонкая вертикальная черта 1px × 14px цвета `hairlineDivider` с
   отступом 6px справа от S, перед началом слота системных кнопок окна.
3. Внутренние отступы текстового поля и скроллбар справа: текст подходит
   близко к левому краю окна (~10px), а скроллбар почти вплотную прижат к
   тексту и к границе окна. Просьба: горизонтальный отступ текста 16–20px
   (верх/низ 14px); скроллбар — отступ 2–3px от правого края окна, скругление
   999px (капсула), ширина 5–6px в покое (до 8px при наведении) и мягкий
   полупрозрачный цвет (`black.withOpacity(0.22)` в покое, `0.38` при
   наведении).

**Что выяснено.** Разделитель под HeaderBar уже был сплошным: `HeaderBar`
рисовал его как stroked-линию от левого края бара до правого, а бара занимает
всю ширину окна. Проверено зумом снимка окна (`computer_zoom`, 4×): линия
идёт непрерывно от x = 0 до x = 1568 снимка, под File, Edit, Format, View и
Help alike; белая заливка активной вкладки TabBar начинается на 2–3px ниже
линии и её не перекрывает, поэтому «разрыва» в текущей сборке нет. Причина
наблюдения пользователя, скорее всего, в восприятии: линия очень бледная
(`hairlineDivider` — чёрный темы на 8%), а открытое меню Format перекрывает
её на своём участке.

**Что сделано.**

- Этап 155, `lib/src/header_bar.dart`: линия под баром рисуется залитым
  прямоугольником в `bottomBorderWidth` пикселей (по умолчанию 1) по нижней
  границе бара — точная 1px-линия, привязанная к сетке пикселей, вместо
  stroked-линии; добавлены `controlsDividerColorProperty`,
  `controlsDividerOffsetProperty` (6) и `controlsDividerHeightProperty` (14);
  в `arrangeCore` запоминается место линии между слотом конца бара и кнопками
  окна, в `renderCore` линия рисуется.
- Этап 155, `lib/src/tactile_theme.dart`: тема даёт бару цвет разделителя
  (`palette.hairlineDivider`).
- Этап 156, `lib/src/scroll_bar.dart`: новое свойство `thumbThicknessProperty`
  (`StateValue<double>`) — ширина большого пальца поперёк направления
  прокрутки; ширина 0 означает прежнее поведение (палец отдаёт по 2px от
  краёв бара). Палец встаёт в середину бара. Радиус углов ограничен половиной
  меньшей стороны пальца, поэтому радиус 999 даёт капсулу.
- Этап 156, `lib/src/text_view.dart`: новое свойство `paddingProperty`
  (`EdgeInsets`) — отступ документа внутри контрола; скроллбар остаётся у
  самого края контрола, а текст отходит от краёв на отступ.
- Этап 156, `lib/src/tactile_theme.dart`: полоса прокрутки темы — без дорожки,
  палец-капсула цвета текста темы (чёрный на 22% и на 38% под указателем),
  ширина 6px и 8px под указателем, радиус 999.
- Этап 156, `example/native_notepad.dart`: текст документа отступает от краёв
  на 18px по горизонтали и на 14px по вертикали.
- Этап 157, документация: `doc/controls.md` (свойства бара, полосы прокрутки и
  `TextView.padding`), `doc/themes.md` (раздел «The chrome of an application»).

**Что проверено.**

- Тест `test/header_bar_test.dart`: линия под баром идёт от левого края бара
  до правого и занимает ровно `bottomBorderWidth` пикселей; тонкая линия
  стоит на 6px правее последнего виджета слота конца и по центру высоты бара;
  бар без цвета линии не рисует её.
- Тест `test/scroll_bar_test.dart`: палец берёт ширину, которую назвала тема,
  и стоит в середине бара; под указателем он растёт; радиус 999 даёт капсулу
  (радиус равен половине ширины пальца).
- Тест `test/text_view_test.dart`: отступ уводит текст от краёв контрола, а
  контрол без отступа держит текст у края.
- Тест `test/tactile_theme_test.dart`: полоса прокрутки темы — без дорожки,
  палец цвета текста темы на 22% и радиусом 999.
- Визуальная проверка (`tool/probe_notepad_look.dart`, удалена): палец полосы
  прокрутки — капсула у правого края холста, текст документа отстоит от
  краёв, вертикальная линия между S и кнопкой окна на месте.
- Гейт: `dart format` — 406 файлов, 0 изменений; `dart analyze` — «No issues
  found!»; `dart test` — 1947 тестов проходят, 3 пропущены.

**Что не проверено.**

- Состояние под указателем полосы прокрутки (палец шире на 8px) снять в фоне
  нельзя: указатель не достаёт до окна SDL без foreground-эскалации.
- macOS и Linux проверить на этой машине нельзя.

---

### 2026-12-28 — этапы 151–154: squircle (скруглённый угол с непрерывной кривизной)

**Что было.** Пользователь предложил заменить обычный RRect на squircle — угол, у
которого кривизна непрерывна: в RRect в точке перехода прямой в дугу вторая
производная кривизны скачком, и на большом радиусе глаз видит «излом». Squircle
начинает изгибаться раньше и плавнее, поэтому окно, карточка, поповер и диалог
выглядят «мягче и целостнее». Пользователь дал и точные указания: где применять
(окно, карточка, поповер, диалог), где не применять (мелкие контролы с
радиусом ≤ 8, капсулы, вложенные концентрические элементы), как сглаживание
задавать (`cornerSmoothing`: 0.0 — обычный RRect, 0.6 — стандарт Figma/Apple) и
почему рамка, блик и тень должны строиться тем же генератором, иначе в углах
появятся зазоры.

**Что выяснено.** Форма Figma — не суперэллипс, а кубическая кривая Безье, дуга
окружности и снова кубическая кривая: дуга остаётся той же вписанной окружностью,
что и у обычного скругления, а сглаживание подрезает её края и заменяет их
«плечами». Числа угла (по Daniel Furse, Figma 2018): `β = 45°·s`,
`p = (1+s)·r`, `ℓ = r(cos β − sin β)`, `d = r(1 − cos β)`,
`c = r·tan(β/2)·cos β`, `b = [r(s + sin β) − r·tan(β/2)·cos β]/3`, `a = 2b`, дуга
ведёт `90°(1 − s)`, и тождество `(a+b+c) + ℓ + d = p`. Угол занимает `(1+s)`
радиусов по каждой стороне, поэтому сглаживание ограничено длиной ребра: сначала
уменьшается радиус, потом — само сглаживание.

**Что сделано.**

- Этап 151, `native/src/dui_squircle.h` (новый файл, только заголовок):
  `squircle_corner(smoothing)` считает числа угла, `squircle_path(path, rect,
  radius_x, radius_y, smoothing)` строит путь формы через `SkPathBuilder`
  (`moveTo`, `rCubicTo`, `arcTo`, `lineTo`, `close`); радиусы по осям
  поддерживаются, радиус и сглаживание клампятся по бюджету ребра.
- Этап 151, `native/src/dui_native.cpp`: `DuiShapeKind` (`kRect`, `kRounded`,
  `kSquircle`), поле `smoothing` в ключе формы (ключ сравнения и хеша),
  `draw_rect_with_effects` и `render_shape_image` переведены с `bool rounded` на
  вид формы и сглаживание; новые вызовы `dui_draw_squircle_rect` и
  `dui_window_push_clip_squircle`, новый вызов `dui_window_set_corner_smoothing`
  (в `DuiWindow` добавлено поле `corner_smoothing`); фон окна рисуется
  squircle-путём, когда сглаживание больше нуля; ABI 32.
- Этап 151, `native/include/dui_native.h`: объявления новых вызовов с
  doc-комментариями.
- Этап 152, `lib/src/drawing.dart`: у `DrawingContext` появились
  `pushClipSquircle` и `drawSquircleRect`.
- Этап 152, `lib/src/recording_renderer.dart`: команды
  `DrawSquircleRectCommand` и `PushClipSquircleCommand`.
- Этап 152, `lib/src/native/native_bindings.dart`: ABI 32, typedef'ы и lookup'ы
  трёх новых вызовов, обёртки `pushClipSquircle` и `setCornerSmoothing`.
- Этап 152, `lib/src/native/sdl_skia_host.dart`: `NativeDrawingContext` рисует и
  режет squircle; хост сообщает системе о сглаживании углов окна.
- Этап 152, `lib/src/control_look.dart`: `paintControlBody`, `paintControlFrame`,
  `paintControlBorder` и `paintControlGloss` знают о сглаживании, поэтому тело,
  рамка и блик строятся одной и той же кривой.
- Этап 152, `lib/src/window.dart`: свойство `cornerSmoothing` окна и
  `resolvedCornerSmoothing`; окно режет своё содержимое squircle-клипом, а линия
  вокруг окна рисуется squircle-путём — зазоров в углах нет. У
  `WindowFrameHandler` появился `setWindowCornerSmoothing`.
- Этап 152, `lib/src/surface.dart`, `dialog.dart`, `menu.dart`, `toast.dart`,
  `tooltip.dart`: у крупных форм есть свойство `cornerSmoothing` и
  `resolvedCornerSmoothing` (у формы без радиуса сглаживание всегда ноль).
- Этап 153, `lib/src/scale.dart`: класс `CornerSmoothing` с шагами `none` (0) и
  `squircle` (0.6) — токены сглаживания рядом с токенами радиусов `Radii`.
- Этап 153, `lib/src/tactile_theme.dart`: окно — радиус `Radii.r12` (было 9) и
  сглаживание 0.6; карточка, диалог, меню и тост — сглаживание 0.6.
- Этап 153, `lib/src/aqua_theme.dart`: окно — `Radii.r12` и сглаживание 0.6;
  меню (поповер) — радиус 12 (было 5) и сглаживание 0.6; добавлены стили карточки
  и диалога со сглаживанием 0.6. Мелкие контролы обеих тем остались на обычном
  RRect.
- Этап 154, документация: `doc/app.md` (сглаживание углов окна), `doc/themes.md`
  (раздел «The smoothing of the corners» и пример стиля окна), `doc/controls.md`
  (сглаживание крупных форм), `doc/deployment.md` (ABI 32 и правило бюджета
  ребра).

**Что проверено.**

- Геометрия сверена с эталоном: путь, построенный нативным кодом, совпадает с
  путём замкнутой формы Figma (те же формулы, независимая реализация) до 0.1
  пикселя по профилю угла в каждой строке — и в верхнем левом, и в нижнем
  правом углу.
- Проба по пикселям окна (`tool/probe_squircle_pixels.dart`, удалена): при
  сглаживании 0 край угла начинается на 87-м пикселе строки, при сглаживании
  0.48 — на 103-м, то есть прямая часть ребра становится длиннее, а дуга остаётся
  той же вписанной окружностью. Это и есть поведение squircle.
- Тест `test/native_abi_test.dart`: «the corners of a squircle differ from the
  corners of a circle» — пиксели угла отличаются от угла окружности, а край
  остаётся сглаженным (есть пиксели с частичной альфой); сглаживание вне
  диапазона 0…1 отвергается.
- Тест `test/squircle_test.dart`: карточка, диалог, меню, тост и подсказка
  рисуются squircle, форма без радиуса остаётся круглой, сглаживание не выходит
  за диапазон 0…1.
- Тест `test/window_frame_test.dart`: окно со сглаженными углами режет содержимое
  squircle-клипом, линия вокруг окна — squircle, а хост слышит о сглаживании.
- Тесты тем: тема Tactile даёт крупным формам сглаживание 0.6 и оставляет мелкие
  контролы на обычном RRect; тема Aqua — то же.
- Визуальная проверка «Блокнота» фоновой доставкой: угол окна настоящий, край
  плавный.
- Гейт: `dart format` — 406 файлов, 0 изменений; `dart analyze` — «No issues
  found!»; `dart test` — 1937 тестов проходят, 3 пропущены.

**Что не проверено.**

- macOS и Linux: геометрия построена в Skia, поэтому она одинакова везде, но
  проверить можно только на чужих машинах.
- Собственная тень окна: у прозрачного окна системной тени нет, свою тень
  программа по-прежнему не рисует.
- Готовые библиотеки в `build/dist` старее коммита, который поднял ABI, —
  пересборка всех платформ нужна в CI перед релизом (`tools/release_check.py` на
  этом падает).

### 2026-12-28 — этапы 147–149: прозрачное окно вместо региона окна

**Что было.** После этапа 146 пользователь посмотрел на угол окна и увидел
«лесенку»: регион окна (`SetWindowRgn`) режет углы по пикселям, и край угла
получается ступенчатым. Пользователь дал рецепт, как от этого избавиться:
единый кроссплатформенный подход — не вырезать форму окна, а отдать системе
альфа-канал буфера кадров. По Windows: окно с `SDL_WINDOW_BORDERLESS |
SDL_WINDOW_TRANSPARENT`, кадр очищается в `rgba(0,0,0,0)`, фон рисуется как
сглаженный скруглённый прямоугольник (Skia/Impeller/MSAA), для Vulkan и D3D12
`compositeAlpha` = PRE/POST_MULTIPLIED, а не OPAQUE. По macOS: либо нативное
скругление через `NSWindowStyleMaskFullSizeContentView` с прозрачным
заголовком и спрятанными кнопками, либо полностью кастомный рендеринг с
прозрачным буфером и тенью в шейдере. По Linux: `SDL_WINDOW_TRANSPARENT |
SDL_WINDOW_BORDERLESS` работает из коробки при композиторе, окно получает
32-битный ARGB-визуал, а композитор блендит краевые полупрозрачные пиксели.

**Что выяснено.** SDL 3.2 умеет прозрачные окна на всех трёх системах: на
Windows `WIN_CreateWindow` вызывает `DwmEnableBlurBehindWindow` с пустым
регионом (из-за этого альфа буфера окна становится прозрачной), на macOS
ставит `nswindow.opaque = NO`, `nswindow.hasShadow = NO` и чистый фон, на
Wayland снимает «непрозрачную область» поверхности, на X11 берёт 32-битный
ARGB-визуал. Флаг `SDL_WINDOW_TRANSPARENT` даётся окну только при его
создании, поэтому прозрачность решается в момент создания окна. Наш растр-путь
кладёт кадр в текстуру `SDL_PIXELFORMAT_RGBA32` и выводит её через
`SDL_RenderTexture`, поэтому текстуре прозрачного окна нужен режим
`SDL_BLENDMODE_NONE` (иначе альфа смешивается с очисткой экрана), а очистка
рендерера — в `(0,0,0,0)`. GPU-путь (Vulkan) кладёт кадр в `SkSurface` с
`kRGBA_8888` и `kPremul` и выводит его в swapchain: там нужен `compositeAlpha =
VK_COMPOSITE_ALPHA_PRE_MULTIPLIED_BIT_KHR` и режим `kSrc` при копировании,
иначе альфа смешается с тем, что было в картинке swapchain.

**Что сделано.**

- Этап 147, `native/src/dui_native.cpp` и `native/include/dui_native.h`: ABI 30 →
  31; `dui_window_create` и `dui_window_create_child` принимают флаг
  прозрачности, окно создаётся с `SDL_WINDOW_TRANSPARENT`; новая функция
  `paint_background` очищает кадр в прозрачный цвет и рисует фон окна как
  сглаженный скруглённый прямоугольник (радиус — в пикселях, по масштабу
  содержимого); регион окна (`CreateRoundRectRgn`, `SetWindowRgn`) и вызовы DWM
  убраны, поля `region_width`, `region_height`, `region_radius` удалены, в
  `DuiWindow` добавлено поле `transparent`; растр-путь очищает рендерер в
  `(0,0,0,0)` и кладёт текстуру в режим `SDL_BLENDMODE_NONE`.
- Этап 147, `native/src/dui_gpu.h`, `dui_gpu_vulkan.cpp` и `dui_gpu_stub.cpp`:
  `dui_gpu::Window::create` знает о прозрачности окна; swapchain прозрачного
  окна получает `compositeAlpha = PRE_MULTIPLIED` (иначе `POST_MULTIPLIED`),
  а кадр копируется в картинку swapchain в режиме `kSrc`, чтобы альфа не
  смешалась с содержимым картинки.
- Этап 148, `lib/src/native/native_bindings.dart`: ABI 31; у `windowCreate` и
  `windowCreateChild` появился необязательный последний аргумент — флаг
  прозрачности, поэтому старые вызовы в тестах остались как были.
- Этап 148, `lib/src/native/sdl_skia_host.dart`: окно без системной рамки
  создаётся прозрачным.
- Этап 148, `lib/src/window.dart`: у окна появилось свойство
  `wantsTransparentFrame` — окно без системной рамки рисует рамку сама, поэтому
  оно прозрачно.
- Этап 149, проверка на Windows: «Блокнот» запущен и на GPU-пути, и на
  растр-пути (`DUIX_GPU=0`); в обоих случаях углы окна скруглены сглаженно, а
  сквозь них виден фон рабочего стола.

**Что проверено.**

- Проба `tool/probe_alpha.dart`: альфа углового пикселя прозрачного окна — 0,
  внутри окна — 255, а по дуге угла альфа идёт плавно (5, 75, 113, 216 …), то
  есть край сглажен, а не ступенчатый. Та же проба с обрезкой содержимого
  (`pushClipRRect`) даёт такую же плавную дугу — значит, сглажен и сам clip
  Skia. Проба удалена после проверки.
- Визуальная проверка «Блокнота» фоновой доставкой: верхний и нижний углы
  окна настоящие — сквозь них видно окно программы, которое лежит под
  «Блокнотом», а край угла плавный. Проверено и на GPU-пути, и на растр-пути.
- Тест `test/native_abi_test.dart`: прозрачное окно держит альфу каждого
  пикселя — угол прозрачный, середина непрозрачная, а по дуге есть пиксели с
  частичной альфой.
- Гейт: `dart format` — 406 файлов, 0 изменений; `dart analyze` — «No issues
  found!»; `dart test` — 1925 тестов проходят, 3 пропущены.

**Что не проверено.**

- macOS и Linux: прозрачность там реализована по рецепту SDL (на macOS —
  `nswindow.opaque = NO` и прозрачный слой Metal, на Wayland — снятая
  «непрозрачная область», на X11 — ARGB-визуал), но проверить можно только на
  чужих машинах.
- Тень окна: у прозрачного окна системной тени нет (Windows и macOS убирают её
  сами), свою тень программа должна рисовать сама — сейчас она этого не
  делает.
- Прозрачность решается при создании окна, поэтому окно, потерявшее системную
  рамку уже после показа, остаётся с системной рамкой.

### 2026-12-28 — этап 146: углы окна режет регион окна

**Что было.** Пользователь прислал снимок угла окна и сказал: само окно всё
ещё квадратное в Windows 11, хотя отрисовка duix идёт со скруглением. То есть
наша линия вокруг окна идёт по дуге, а само окно в системе остаётся
прямоугольным, и в углу видно не рабочий стол, а цвет окна.

**Что выяснено.** Проба нативного слоя (`tool/probe_clip.dart`) показала, что
обрезка по скруглению работает: угловой пиксель окна остался фоном, а не
красным прямоугольником, — то есть `dui_window_push_clip_rrect` и
`clipRRect` Skia режут рисунок правильно. Значит, дело не в отрисовке, а в том,
что система не режет углы окна. Окно SDL на Windows — это `WS_POPUP`, а
`DWMWA_WINDOW_CORNER_PREFERENCE` округляет только окна с рамкой системы, так
что для окна без рамки оно ничего не делает.

**Что сделано.** `native/src/dui_native.cpp`: вместо DWM углы окна режет
регион окна — `CreateRoundRectRgn` и `SetWindowRgn`, поэтому система показывает
только то, что регион называет, и в углах виден рабочий стол. Регион строится
по размеру окна в пикселях и по радиусу, взятому в единицах содержимого окна,
и обновляется при смене размера, при разворачивании и при восстановлении окна;
окно с рамкой системы и развёрнутое окно региона не имеют. В `DuiWindow`
добавлены поля `bordered`, `region_width`, `region_height`, `region_radius`.
`lib/src/native/sdl_skia_host.dart`: хост сообщает системе о радиусе углов
сразу при создании окна. Из `CMakeLists.txt` убрана библиотека `dwmapi`, из
`dui_native.cpp` — вызовы DWM.

**Что проверено.**

- Визуальная проверка «Блокнота» фоновой доставкой: верхний левый и верхний
  правый углы окна теперь настоящие — в них видно рабочий стол, а линия
  вокруг окна идёт по скруглению.
- Проба `tool/probe_clip.dart`: угловой пиксель окна после обрезки — фон, а не
  заливка (проба удалена после проверки).

**Что не проверено.**

- Край угла у системы ровный по пикселям, а не сглаженный: регион окна —
  это лестница с шагом в пиксель. Сглаженный край даёт только прозрачное
  окно (`WS_EX_LAYERED` и `UpdateLayeredWindow`), чего SDL на Windows не умеет.
- macOS и Linux: углы там остаются прямыми — SDL не умеет прозрачные окна на
  этих системах.

### 2026-12-27 — этапы 143–145: кнопки окна, шапка и скругление угла окна

**Что было.** Пользователь посмотрел на «Блокнот» с новой шапкой и назвал три
замечания. Первое: кнопки окна не примыкают к краям — сверху и справа видны
отступы, блок кнопок должен стоять вплотную (`top: 0`, `right: 0`, без полей и
зазоров), а сама кнопка должна быть 46×36 — во всю высоту полосы; корневой
слой окна должен обрезаться по радиусу 8–10 px, а внешняя граница окна в 1 px
(черный 0.15) — рисоваться поверх всех детей, включая красную кнопку ×, чтобы
её заливка повторяла скругление угла. Второе: иконки — □ × были бледно-серыми и
выглядели неактивно; нужен цвет основного текста (#1A1A1A в светлой теме,
#F3F3F3 в тёмной), иконка 10×10 px, толщина линии 1.2 px и смещение на полпикселя
для чётких пикселей; заливка под курсором — чёрный 0.06 (белый 0.08 в тёмной
теме), при нажатии 0.10, а у × — нативный красный #C42B1C с белым крестиком и
#B22417 при нажатии. Третье: шапка выглядела рыхло — двухстрочный заголовок
раздувал её высоту, нужен строго однострочный заголовок с многоточием, фиксированная
высота шапки 36 px и подтянутая вплотную полоса вкладок, плюс зазор 8 px между
группой B I U S и кнопкой свернуть.

**Что сделано.**

- Этап 143, `lib/src/header_bar.dart`: у `_WindowControls` кнопки стали 46×36 и
  встали вплотную к верхнему и правому краю полосы (без отступов и зазоров),
  зазор `controlsGap` (8) перед блоком кнопок; иконки 10×10 px, толщина линии
  1.2 px, координаты на полпикселя (линия «—» на `y + 0.5`, рамка □ и крестик
  на 4.5 от центра), цвет иконки из темы; состояния: под курсором — заливка
  темы, при нажатии — заливка темы, у × — красный системы (#C42B1C / #B22417)
  с белым крестиком; действие кнопки теперь срабатывает при отпускании над той же
  кнопкой, а не при нажатии. Новые свойства шапки: `controlsHeight`,
  `controlsButtonWidth`, `controlsGap`, `controlsIconSize`, `controlsIconWidth`,
  `controlsIconColor`, `controlsHoverFill`, `controlsPressedFill`,
  `controlsCloseHoverFill`, `controlsClosePressedFill`, `controlsCloseIconColor`.
  Высота шапки по умолчанию 42 → 36. `lib/src/tactile_theme.dart`: палитра
  получила `windowControlHover` (чёрный 6% / белый 8%), `windowControlPressed`
  (10% / 12%), `windowControlCloseHover` (#C42B1C) и `windowControlClosePressed`
  (#B22417); `Style<HeaderBar>` — высота 36, кнопки 46×36, зазор 8, иконка
  10×10 / 1.2, цвет иконки — `palette.text`; высота полосы вкладок 34 → 30.
  `example/native_notepad.dart`: заголовок документа стал однострочным с
  многоточием (`ellipsize: Ellipsize.end`).
- Этап 144, скругление окна и рамка: `native/src/dui_native.cpp` и
  `native/include/dui_native.h` — ABI 29 → 30, новые вызовы
  `dui_window_push_clip_rrect` (Skia `clipRRect`) и `dui_window_set_corner_radius`;
  `lib/src/drawing.dart` — `pushClipRRect` в контексте рисования;
  `lib/src/native/sdl_skia_host.dart` и `lib/src/recording_renderer.dart` —
  реализации контекста; `lib/src/window.dart` — свойства `cornerRadius`,
  `borderColor`, `borderWidth`, `resolvedCornerRadius` (у окна с системной
  рамкой и у развёрнутого окна радиус нулевой), обрезка корневого слоя окна по
  скруглённому прямоугольнику и отрисовка линии поверх всех слоёв;
  `WindowFrameHandler` — метод `setWindowCornerRadius`.
  Тема Tactile: окно без системной рамки скругляется на 9 px, вокруг него
  рисуется волосяная линия `0x26000000`.
- Этап 145: пример и визуальная проверка на живой машине.

**Что проверено.**

- Тесты: `test/header_bar_test.dart` — добавлены проверки прижатия блока кнопок
  к краям полосы и зазора перед ним, тема — новая высота 36 и значения кнопок;
  `test/window_frame_test.dart` (новый, 4) — скругление корневого слоя, окно с
  системной рамкой без скругления, линия поверх содержимого, хост узнаёт о
  радиусе; `test/native_abi_test.dart` — новые вызовы и их ошибки на нулевых
  аргументах.
- Визуальная проверка «Блокнота» фоновой доставкой: кнопки окна стоят вплотную
  у правого верхнего угла, иконки тёмные и чёткие, шапка 36 px, заголовок
  «Untitled» истинно по центру одной строкой, полоса вкладок подтянута под
  шапку, углы окна скруглены, тонкая линия идёт по краю окна.
- Нативная библиотека пересобрана: `cmake --build native/build --target dui_native`.

**Что не проверено.**

- Заливка кнопки × под курсором в фоне не проверяется: `computer_drag` и
  наведение по окну класса `SDL_app` требуют foreground, а foreground-эскалация
  на машине пользователя недопустима. Проверено по коду: заливка рисуется
  прямоугольником кнопки, а корневой слой окна обрезан по скруглению, поэтому
  заливка повторяет форму угла.
- macOS и Linux требуют чужих машин: скругление угла окна там не сделано
  (SDL не умеет прозрачные окна на этих системах), поэтому углы остаются
  прямыми, а линия вокруг окна рисуется по радиусу 9 px.

### 2026-12-27 — этапы 139–142: шапка окна по образцу Adw.HeaderBar

**Что было.** Пользователь прислал дизайн-документ «TactileHeaderBar» — шапка
окна для кроссплатформенного десктоп-тулкита: три слота (start / center /
end), истинное центрирование центрального слота, умные системные кнопки окна
(слева на macOS, справа на Windows/Linux), drag-зона окна, borderless-окно и
стилизация внутри шапки. Пользователь выбрал полный объём вместе с нативной
частью, а не только Dart-виджет.

**Что сделано.**

- Этап 139, нативный фундамент: `native/include/dui_native.h` и
  `native/src/dui_native.cpp` — ABI 28 → 29; новые вызовы
  `dui_window_set_bordered`, `dui_window_set_drag_regions`,
  `dui_window_set_resize_border`, `dui_window_start_drag`,
  `dui_window_minimize`, `dui_window_maximize`, `dui_window_restore`,
  `dui_window_is_maximized`, `dui_platform`; структура `DuiDragRegion` и поля
  `drag_regions`/`resize_border` у `DuiWindow`; обратный вызов
  `window_hit_test` — `SDL_HITTEST_DRAGGABLE` и восемь зон ресайза, координаты
  в единицах контента через `content_to_window_units`.
  `lib/src/native/native_bindings.dart` — typedef'ы и lookup'ы под ABI 29.
  `lib/src/platform.dart` (новый) — `enum PlatformFamily { macOS, windows,
  other }`. `lib/src/window.dart` — интерфейс `WindowFrameHandler`, на
  `Window`: `frameHandler`, `platform`, `hasSystemFrame`, `dragRegions`,
  `resizeBorder`, `minimize()`, `maximize()`, `restore()`, `isMaximized`.
  `lib/src/ui_element.dart` — те же хост-методы в `WindowHost`.
  `lib/src/native/sdl_skia_host.dart` — `SdlSkiaHost implements
  WindowFrameHandler`, `_pushDragRegions` (calloc/free, четыре double на
  регион), применение рамки, зон drag и зоны ресайза при создании окна.
- Этап 140, виджет: `lib/src/header_bar.dart` (новый) — `HeaderBar` со
  слотами `start`/`center`/`end`, истинным центрированием (идеал — центр окна,
  кламп в коридор между слотами; при нехватке места центральный виджет берёт
  жёсткую ширину и режет текст), `_tellWindowAboutDragRegions` — свободные
  промежутки полосы как drag-регионы окна; `WindowControlsPlacement`
  (`auto`, `left`, `right`, `none`); внутренний `_WindowControls` рисует либо
  три круглых «светофора» macOS (12 px, зазор 8, отступ 14, цвета
  FF5F57/FFBD2E/28C840, глифы при наведении), либо три плоские кнопки
  Windows (36×28, красная подложка на закрытии, глифы линиями). Клики зовут
  `window.minimize()`, `maximize()`, `restore()`, `close()`.
  `lib/src/tactile_theme.dart` — `Style<HeaderBar>`: фон `surfaceBase`, линия
  `hairlineDivider`, высота 40, поля 10, интервал 6, зазор между слотами 12,
  высота контролов 28. Экспорт из `lib/dui.dart`.
- Этап 141, «Блокнот»: `example/native_notepad.dart` — шапка
  `HeaderBar(start: [_menu], center: _titleLabel, end: [B, I, U, S])`,
  отдельная полоса форматирования удалена и разделители перестроены,
  `_window..hasSystemFrame = false ..resizeBorder = 6`, `_updateTitle()`
  обновляет и заголовок окна, и имя активного документа.
- Этап 142, документация: `doc/controls.md` — раздел «The title bar of the
  window»; `doc/themes.md` — значения шапки в теме Tactile; `doc/app.md` —
  окно без рамки, `hasSystemFrame`, `resizeBorder`, `platform`; и семейство
  системы; `doc/deployment.md` — ABI 29.

**Что проверено.**

- Гейт этапов: `dart format` — без изменений, `dart analyze` — «No issues
  found!», `dart test` — 1917 тестов проходят, 3 пропущены.
- Тесты: `test/header_bar_test.dart` (8) — высота полосы, слоты у краёв,
  истинное центрирование (центр на 160 при окне 400), сдвиг при тесноте,
  drag-регионы не перекрывают кнопку, кнопки окна у правого края,
  `controlsPlacement: none`, значения темы; `test/native_abi_test.dart` — группа
  «the frame of a window answers the pointer of the system» (рамка, drag,
  ресайз, старт перетаскивания, minimize/maximize/restore, maximized,
  платформа и ошибки на нулевых аргументах).
- Визуальная проверка «Блокнота» фоновой доставкой: окно без системной
  рамки, своя шапка — «File Edit Format View Help» слева, «Untitled» истинно
  по центру, B I U S справа, кнопки окна (─ □ ×) у правого края; клик по □
  развернул окно на весь экран (в дереве доступности появились системные
  «Свернуть/Восстановить/Закрыть»), повторный клик вернул размер, клик по ×
  закрыл окно.
- Нативная библиотека пересобрана: `cmake --build native/build --target
  dui_native`; предупреждение `-Wunused-parameter` про `win` убрано через
  `(void)win;`.

**Что не проверено.**

- Перетаскивание окна мышью и ресайз за краем в фоне проверить нельзя:
  `computer_drag` по окну класса `SDL_app` требует foreground, а
  foreground-эскалация на машине пользователя недопустима. Косвенное
  подтверждение есть: система классифицировала точку в шапке как caption
  (WM_NCHITTEST), то есть hit-test работает.
- macOS и Linux требуют чужих машин: hit-test в SDL 3.2 поддержан на Windows,
  macOS, Wayland и X11, но проверен только на Windows.
- Библиотеки macOS arm64 и Linux x64 под ABI 29 не пересобраны: для релиза
  нужны сборки всех платформ.

### 2026-12-26 — этапы 133–138: пять замечаний по вкладкам, прокрутке и заголовку окна

**Что было.** Пользователь показал «Блокнот» с длинными именами файлов и назвал
пять замечаний: вкладки растягиваются под всю длину имени, из-за чего третья
вкладка и кнопка «+» уезжают за экран; кнопка «+» не должна уезжать при 10–20
вкладках; при переключении вкладки лента должна плавно прокручиваться, колесо
мыши должно двигать её по горизонтали, а обрезанный край должен читаться
градиентом; заголовок окна не совпадает с активной вкладкой; у многострочного
текста не должно быть горизонтального скролла при включённом переносе строк.

**Что сделано.**

- Этап 133, `tabs.dart` (`TabButton`): свойства `maxTabWidth`, `minTabWidth`,
  `selectedMinTabWidth` (все `double?`, дефолт `null` = ширина по заголовку) и
  `ellipsisGap` (дефолт 8); геттер `isTruncated`. Ширина считается приватным
  `_metrics()`, который возвращает запись
  `({double width, double titleRoom, bool isTruncated})`; обрезанный заголовок
  рисуется через `_titleLayout(room)` с `Ellipsize.end`, полный —
  `_naturalTitleLayout()`. Крестик всегда стоит у правого края вкладки.
  `text_rendering.dart`: `textLayout` и `namedTextLayout` приняли необязательный
  `ellipsize`. `tooltip.dart`: у `Tooltip` появилось `isEnabled`. Вкладка держит
  свой `Tooltip` с задержкой 400 мс и включает его только при `isTruncated`.
- Этап 134, `tabs.dart` (`TabBar`): две зоны — прокручиваемая лента и
  закреплённая часть. Пока вкладки помещаются, часть стоит сразу после
  последней вкладки; когда не помещаются, лента получает
  `viewport = ширина − (часть + trailingGap)`, а часть — у правого края с
  отступом `trailingGap` (дефолт 8). Лента рисуется внутри
  `pushClipRect(stripViewport)`, обрезанная вкладка не принимает клик.
  Публичные `scrollOffset`, `maxScrollOffset`, `isScrollable`, `stripViewport`,
  `scrollBy`.
- Этап 135, `tabs.dart` (`TabBar`): вертикальное колесо над полосой
  транслируется в горизонтальную прокрутку (`wheelScrollDistance` 48);
  `ensureVisible`/`ensureSelectedVisible` с запасом `ensureVisibleMargin` (16) и
  анимацией `scrollDuration` (180 мс, `Duration.zero` — прыжок), запуск из
  `arrangeCore` по флагу `_followsSelected`; `fadeWidth` (16) и `fadeColor`
  (по умолчанию `background` полосы) рисуют градиент от прозрачного к цвету
  полосы на краях, которые режут вкладку. Направление градиента исправлено
  после визуальной проверки: цвет полосы ложится на сам край, который режет
  вкладку, и сходит на нет внутрь полосы (иначе обрезка читалась как резкий
  срез, а не как затухание).
- Этап 136, заголовок окна: `dui_window_set_title` в
  `native/include/dui_native.h` и `native/src/dui_native.cpp`, ABI 27 → 28 с
  обеих сторон; `windowSetTitle` в `native_bindings.dart`; `Window.titleHandler`
  и вызов из сеттера `Window.title`; `SdlSkiaHost._setTitle`. Пример уже
  вызывал `_updateTitle()` из `_pageChanged` — теперь заголовок доходит до
  системы. Библиотека пересобрана (`cmake --build native/build`).
- Этап 137: подтверждено, что `TextView` переносит строки по `_layoutWidth` и
  не имеет горизонтального скролла вообще (только вертикальный `ScrollBar`,
  колесо читает только `deltaY`); свойства `wordWrap` в пакете нет. Полоса
  слева на снимке пользователя — окно позади «Блокнота». Изменений в
  библиотеке не потребовалось, добавлены тесты.
- Этап 138, `tactile_theme.dart`: `TabButton` — `maxTabWidth` 200,
  `minTabWidth` 60, `selectedMinTabWidth` 96, `ellipsisGap` 8. Aqua и blueprint
  не тронуты.

**Что проверено.**

- Тесты: `test/tabs_test.dart` — группы «The width of a tab» (5), «The two
  zones of the bar» (5), «The scroll of the strip» (6);
  `test/native_abi_test.dart` — смена заголовка и ошибки на нулевых аргументах;
  `test/window_title_test.dart` (3) — `Window.title` зовёт обработчик хоста;
  `test/text_view_test.dart` — группа «The wrap of the lines of the text» (3);
  `test/tactile_theme_test.dart` — значения ширины и обрезка длинного имени.
- Гейт после каждого этапа: `dart format` без изменений, `dart analyze` — «No
  issues found!», `dart test` — 1899 проходят, 2 пропущены (после этапа 137;
  этапы 135 и 136 — 1892 и 1896).
- Один прогон упал на четырёх тестах буфера обмена
  (`Couldn't open clipboard`) — буфер был занят другой программой; при повторе
  все нативные тесты прошли.
- Визуальная проверка (фоновая доставка, временный стенд с восемью вкладками
  и длинными именами, стенд удалён после проверки): вкладки не шире 200 px,
  длинное имя обрезано троеточием, крестик стоит у правого края вкладки,
  кнопка «+» закреплена у правого края и не уезжает за экран, лента
  прокрутилась к выбранной вкладке с запасом 16 px, обрезанный левый край
  вкладки затухает в фон полосы, а заголовок окна в самой системе сменился на
  имя активного документа (проверено и по заголовку окна, и по дереву
  доступности); подсказка с полным именем файла показалась при наведении на
  обрезанную вкладку.
- Исправление после проверки: направление градиента затухания было обратным
  (прозрачно у самого края, непрозрачно внутри) — теперь цвет полосы ложится на
  край, который режет вкладку, и сходит на нет внутрь. Тест проверяет оба
  края градиента.

**Что дальше.** Наведение и тултип проверены тестом, а не глазами: в фоновом
окне SDL указатель не двигается без клика. `CHANGELOG.md` не тронут, ничего не
закоммичено.

### 2026-12-26 — этапы 127–132: пять замечаний по хрому «Блокнота»

**Что было.** Пользователь посмотрел на «Блокнот» после этапов 122–126 и назвал
пять замечаний: буквы B, I, U на кнопках тулбара прижаты к левому краю; в меню
слева ~28 px пустоты (резерв под галочку), а хоткей `Ctrl+0` упирается в текст
`Restore default zoom`; разделитель в меню идёт от края до края; крестик вкладки
крупный и висит вплотную к слову, а «+» мелкий и без чёткой центровки; буква
`8` в `UTF-8` почти касается края окна.

**Что сделано.**

- `menu.dart`: `MenuItem` получил свойства `itemPadding` (дефолт 8),
  `hotkeyGap` (дефолт 12) и `separatorInset` (дефолт 0); статические константы
  переименованы в `defaultItemPadding` и `defaultHotkeyGap`. Колонка под галочку
  стала условной: `Menu.keepsCheckColumn` истинна, пока хотя бы один пункт
  меню checkable, и тогда каждый пункт берёт колонку через
  `applyCheckColumn`/`resolvedCheckWidth`; без галочек колонка равна нулю.
  `Menu.measureContentCore` считает ширину как максимум из ширин пунктов и
  `padding*2 + колонка + самый длинный текст + hotkeyGap + самый длинный
  хоткей`, поэтому зазор гарантирован, даже если подпись и хоткей стоят в
  разных пунктах. Меню подписалось на свойства пунктов и перемеряется, когда
  у пункта появляется текст хоткея. Разделитель рисуется с отступами
  `separatorInset` по краям.
- `tabs.dart`: `TabButton` получил `closeGap` (null = старый `gap`),
  `closeStrokeWidth` (дефолт 1.5), `closeHoverSize` (дефолт 0) и
  `closeHoverColor`; крестик теперь рисуется по `_closeRect()`, а кнопка
  слушает `pointerMove`/`pointerLeave` и подсвечивает крестик
  (`isCloseHovered`), рисуя под ним круглую подложку.
- `status_bar.dart`: свойство `padding` (`EdgeInsets`, дефолт — 8 px по
  горизонтали) используется в измерении, раскладке и отрисовке.
- `tactile_theme.dart`: `MenuItem` — `itemPadding` 10, `separatorInset` 10,
  `hotkeyGap` 24; `TabButton` — `padding` 12/8/4/4, `closeSize` 9,
  `closeStrokeWidth` 1.2, `closeGap` 10, `closeHoverSize` 16,
  `closeHoverColor` = `palette.hover`; `StatusBar` — `padding`
  `EdgeInsets.symmetric(horizontal: 12)`.
- `example/native_notepad.dart`: кнопки хрома показывают векторные глифы
  (`text-b`, `text-italic`, `text-underline`, `text-strikethrough`, `plus`)
  вместо шрифтовых букв, окно заполняет `iconTheme` набором `phosphorIcons`;
  кнопка «+» — квадрат 24×24 с глифом 11×11, кнопки стилей — квадрат из
  токена темы (26) с глифом 16×16.

**Что проверено.**

- Тесты: `test/menu_test.dart` (меню без галочки не держит колонку, с галочкой
  держит для всех пунктов, зазор между самым длинным текстом и самым длинным
  хоткеем, перемер при появлении хоткея, отступы разделителя),
  `test/tabs_test.dart` (размер и толщина крестика, круглая подложка под
  указателем), `test/status_bar_test.dart` (симметричный отступ),
  `test/tactile_theme_test.dart` (новые значения стилей).
- Гейт: `dart format` без изменений, `dart analyze` — «No issues found!»,
  `dart test` — 1876 проходят, 2 пропущены.
- Визуальная проверка «Блокнота» (фоновая доставка): глифы B, I, U, S
  центрированы в квадратах, крестик вкладки тонкий и стоит в 10 px от слова,
  «+» — квадрат 24×24 по центру полосы, в меню «Format» текст стоит в 10 px от
  края, разделитель начинается вместе с текстом, в меню «View» колонка
  галочки есть, `UTF-8` отстоит от края окна на 12 px.

**Что дальше.** Наведение на крестик проверено тестом, а не глазами: в
фоновом окне SDL указатель не двигается без клика. `CHANGELOG.md` не тронут.

### 2026-12-26 — этапы 122–126: «хром» приложения (вкладки, меню, тулбар, статус-бар)

**Что было.** Пользователь показал реальное приложение «Блокнот» и назвал четыре
архитектурные болезни, которых не видно на карточках-демо: вкладки оторваны от
полосы и выглядят как кнопки; в меню текст не выстроен по одной вертикали, тень
поповера тяжёлая, между полосами нет разделителя; кнопки тулбара нарисованы
тяжёлыми карточками; хром окна не отделён от холста документа, а статус-бар
крупный, контрастный и прижат к краю. Он выбрал пристыкованные вкладки
Chrome/Win11 и набор токенов хрома в теме Tactile.

**Что сделано.**

- `tabs.dart`: `TabButton` получил `cornerRadius`, `bottomCornerRadius`,
  `selectedFill`, `borderColor`, `borderWidth` и геттеры `resolvedSelectedFill`,
  `resolvedBorderColor`; форма рисуется через `_shapePath()`, линия — через
  `_borderPath()` (открытый путь без нижней кромки у пристыкованной вкладки),
  подчёркивание — только при `underlineWidth > 0`. `TabBar` получил
  `background`, `minHeight` (double?) и элемент `trailing`; порядок отрисовки:
  фон → hairline → кнопки → trailing, чтобы выбранная вкладка перекрывала линию.
- `menu.dart`: `MenuItem` получил `checkWidth` (по умолчанию 16), `checkGap` (4),
  `highlightRadius` и `highlightInset`; плашка подсветки рисуется скруглённой и
  стоит внутри строки.
- `status_bar.dart`: `minHeight` (double?), `borderColor`, `borderWidth` (линия
  сверху внутри бара), `fontFamily`. `label.dart` и `text_rendering.dart` приняли
  `fontFamily`.
- `button.dart`, `tabs.dart`, `status_bar.dart`: высота темы больше не может
  превысить `maxHeight` программы (раньше `clamp` падал с
  `Invalid argument(s): 28.0`, когда тема давала 28px, а программа ограничивала
  26px).
- `tactile_theme.dart`: 11 новых токенов хрома (`tactileCanvasBaseToken`,
  `tactileHairlineDividerToken`, `tactileControlHoverToken`,
  `tactileTextSecondaryToken`, `tactileCaptionSizeToken`,
  `tactileTabBarHeightToken`, `tactileToolbarButtonSizeToken`,
  `tactileStatusBarHeightToken`, `tactilePopoverShadowColorToken`,
  `tactilePopoverShadowBlurToken`, `tactilePopoverShadowOffsetYToken`), палитра
  получила `hairlineDivider` и `popoverShadow`, новый `_popoverLook`; стили
  `Menu`, `MenuItem`, `TabBar`, `TabButton`, `StatusBar`, `Separator`.
- `example/native_notepad.dart`: разделители между меню-баром и тулбаром и между
  тулбаром и холстом; кнопка «+» переехала в `TabBar.trailing`; ghost-кнопки
  тулбара (прозрачные в покое, подложка при наведении, подложка с рамкой в
  выбранном состоянии); `_applyChrome()` читает размеры, caption-шрифт и цвета
  из токенов темы; статус-бар и его подписи — caption 11.5px, textSecondary,
  моноширинное семейство. Значения, равные дефолтам свойств, пишутся через
  `setLocalValue` — иначе стиль темы побеждал бы программу.

**Что проверено.**

- Гейт: `dart format` — без изменений; `dart analyze` — без замечаний;
  `dart test` — 1868 проходят, 2 пропущены, падений нет.
- Новые тесты: полоса вкладок (высота, фон, trailing, отказ от чужого элемента),
  форма пристыкованной и свободной вкладки, отсутствие подчёркивания при нулевой
  ширине, колонка чекмарка и плашка подсветки в меню, высота и линия статус-бара,
  `fontFamily` в `StatusBar` и `Label`, токены и стили хрома в теме Tactile,
  ограничение высоты программой.
- Глазами (фоновая доставка, рабочий стол не трогали): в «Блокноте» вкладка
  пристыкована (верхние углы 8px, нижней границы нет), крестик мелкий, «+»
  стоит в полосе, кнопки B I U S прозрачны, между полосами hairlines, статус-бар
  мелкий и моноширинный; в поповере меню текст «Status bar» и «Next document»
  стоит на одной вертикали, тень широкая и лёгкая. Состояние «выбрано» и
  наведение проверены временным стендом (подложка с рамкой у выбранной кнопки).
  Окна закрыты, стенд удалён.

**Что дальше.** Пристыкованная вкладка сливается с полосой под ней (меню-бар
серый, вкладка белая): если понадобится буквальное слияние вкладки с холстом,
полосы под полосой вкладок должны стать `surfaceElevated` — это решение
пользователя. `CHANGELOG.md` не тронут.

### 2026-12-26 — этап 121: контраст дропдауна, бегунок слайдера, бейдж и контейнер примера

**Что было.** Пользователь прислал три пункта: в тёмной теме текст плейсхолдера
дропдауна остался чёрным на тёмном поле; белый текст на посветлевшем акценте
тёмной темы читается с напряжением (два варианта на выбор); мелкие полировки —
бегунок слайдера сливается с белой карточкой, число в круглом бейдже стоит выше
оптического центра, контейнер кнопки «Radius 12 − 4 = 8» тянется на всю ширину
карточки.

**Что сделано.**

- `combo_box.dart`: плейсхолдер больше не получает снимок цвета при создании.
  Новые `_syncPlaceholderColor()` и `_propertyChanged` держат цвет плейсхолдера
  в шаг с `colorProperty`, поэтому он следует теме и состоянию поля.
- `control_look.dart`: `paintControlBall` принял `borderColor` и `borderWidth` —
  линия стоит внутри края шара.
- `slider.dart`: свойства `thumbBorderColorProperty` (по умолчанию прозрачный) и
  `thumbBorderWidthProperty` (по умолчанию 0), геттеры и `resolvedThumbBorderColor`.
- `tactile_theme.dart`: палитра получила `thumbBorder` и `thumbShadow` (светлая:
  чёрный 18% и 14%, тёмная: 15% и 25%), новый `_sliderThumbLook` (тень blur 3,
  offsetY 1) и сеттеры слайдера с шириной линии 1px. Переключатель оставлен на
  прежнем `_ballLook`.
- `text_rendering.dart`: `capHeightShare` и `opticalTextTop()` — центр по середине
  заглавных букв; `badge.dart` и `checkable.dart` используют его вместо
  центрирования по высоте строки.
- `example/native_tactile_theme.dart`: карточка `concentric` держит размер
  контента (`horizontalAlignment = start`), а smoke-режим проверяет 4px со всех
  четырёх сторон кнопки.

**Что проверено.**

- Гейт: `dart format` — без изменений; `dart analyze` — без замечаний;
  `dart test` — 1842 проходят, 2 пропущены, падений нет.
- Новые тесты: цвет плейсхолдера от темы и от `colorProperty`, линия и тень
  бегунка в теме, линия вокруг бегунка в рендере, центр заглавных в бейдже.
- Глазами (фоновая доставка, рабочий стол не трогали): бегунок в светлой теме с
  видимой границей и тенью, контейнер «Radius 12 − 4 = 8» с равномерными 4px,
  в тёмной теме плейсхолдер «Choose a part» светлый, число в бейдже по центру.
  Окна закрыты, временный стенд удалён.

**Что дальше.** Пункт 2 (акцент тёмной темы) ждёт решения пользователя: глубокий
синий Oklch(0.58, 0.21, 250) с белым текстом или пастельный акцент с тёмным
`onAccent` Oklch(0.15, 0.02, 250). `CHANGELOG.md` не тронут.

### 2026-12-26 — этап 114: радиусы и сглаживание, чёткое кольцо фокуса, сочные акцентные кнопки, колонка 680

**Что было.** Пользователь показал скриншот первого прототипа на своём
рендерере и назвал пять конкретных проблем: слишком маленькие радиусы
(визуально 3–4px) и «зазубренные» углы, грязный размытый focus ring, пыльные
плоские акцентные кнопки (Default, OK), «резиновая» верстка без ограничения
ширины и слишком контрастные обводки карточек на белом фоне. По конфликту с
сеткой 4px он решил: сетку не трогать, кнопкам padding 12×8 (высота выйдет
32–34px вместо 28–30px).

**Что сделано.**

- Этап A, ядро.
  - Кольцо фокуса: `drawFocusRing` получил `offset` — при offset > 0 рисуется
    сплошная линия полной ширины снаружи границ (раздутый RRect, радиус
    растёт на offset), без `MaskFilter.blur`. Новые свойства
    `Control.focusRingOffsetProperty` и
    `Control.focusRingKeyboardOnlyProperty`; `Control.showsFocusRing` и
    `updateFocusSource`; `FocusManager.setFocusSource`, а `Window` сообщает
    источник в `dispatchPointerDown` (мышь) и `dispatchKeyDown` (клавиатура).
    `paintReach` учитывает offset. Кольцо в `templated_control.dart`,
    `list_view.dart` и `data_grid.dart` рисуется по `showsFocusRing`.
  - Кнопка: `Button.defaultButtonLookProperty`,
    `Button.defaultButtonBorderColorProperty` и
    `Button.pulseStrengthProperty` (пульс можно выключить; при нуле анимация
    не запускается).
  - Обводки: новая `paintControlBorder` рисует линию внутри границ со
    смещением на половину ширины (1px-линия попадает ровно в пиксель), радиус
    линии уменьшается на width/2; `paintControlFrame` красит тело и рамку
    вместе. На неё переведены кнопка, поля, комбо, пикер, поверхность, рамка,
    бейдж, диалог, меню, список, тост, чекбокс, свитч, автодополнение и
    попап пикера. Блик `ControlLook.highlightWidth/highlightColor` —
    линия по верхнему краю внутри рамки.
  - Текст чекбоксов и радио центрируется оптически: по середине высоты
    заглавных, а не по середине коробки строки.
- Этап B, тема Tactile. Радиусы: карточка 12, контролы 8 (свитч и слайдер —
  капсула). Кольцо фокуса: glow 0, ширина 3, offset 2.5, только с клавиатуры,
  цвет — акцент с альфой 0.28. Рамка карточки — `cardBorder` с альфой 0.06
  (в тёмной теме — белая 0.08). Акцентная кнопка: градиент
  Oklch(0.62, 0.21, 250) → Oklch(0.55, 0.21, 250) (`#0087FD` → `#0070E5`),
  блик 1px `white` 0.35, своя рамка, пульс выключен. Рамки интерактивных
  контролов в состоянии фокуса — акцент. Padding кнопки 12×8.
- Этап C, пример. `example/native_tactile_theme.dart`: колонка
  `minWidth = maxWidth = 680` по центру окна 1040×720, кнопки по размеру
  контента (`horizontalAlignment = start`), карточки с заголовком и
  контролами (12px между заголовком и контролами, 8px между контролами),
  padding карточки 16.
- Этап D. Тесты: переписан `concentric_radius_test.dart` (14), новые
  `focus_ring_test.dart` (5) и `content_column_test.dart` (4), в
  `tactile_theme_test.dart` добавлены 5 проверок; `control_shape_test.dart`
  поправлен под линию внутри границ. Документация: `doc/themes.md` (кольцо
  фокуса, вид акцентной кнопки, новое правило радиуса, `focus-ring-offset` в
  CSS) и `doc/controls.md`.

**Изменение правила.** Правило concentric-радиуса изменено: явные значения
(программа и тема) больше не уменьшаются поверхностью, а концентрический
радиус никогда не опускается ниже собственного радиуса элемента. Причина —
на скриншоте кнопки в карточках с отступом 16–20px получали радиус 0–4px
именно из-за вычитания инсета. Пример «карточка 12, кнопка на отступе 4 → 8»
сохраняется.

**Что проверено.**

- `dart format` — без изменений; `dart analyze` — без замечаний.
- Полный прогон `dart test` (включая нативные тесты) — 1816 тестов проходят,
  2 пропущены, 2 падают: `native_abi_test.dart` «formatted clipboard
  round-trips text, HTML and binary data» и «native backend works through the
  public Window clipboard API» (чтение HTML-формата буфера возвращает null).
  Эти два теста относятся к буферу обмена, моими правками не затронуты и
  падали до них; раньше они исключались тегом `clipboard`.
- Нативная библиотека пересобрана (`cmake --build native/build --config
  Release`) — правки этапа 4 в `native/src/dui_native.cpp` скомпилированы.
- `dart run example/native_tactile_theme.dart --smoke` — «Native Tactile smoke
  passed: 1 frame rendered»: тема дошла до окна и карточек, радиусы 12 и 8,
  кнопки не растянуты, колонка не шире 680, тени не режутся, переключение
  темы работает.

**Что не проверено и что дальше.**

- Картинка глазами не смотрелась: smoke проверяет числа, а не вид. Снимок
  окна галереи остаётся за пользователем.
- `CHANGELOG.md` не тронут: 0.5.0 уже опубликован, новую версию без решения
  пользователя не завожу.

### 2026-12-26 — этапы 118–120: кнопки прототипа и вес шрифта

**Что было.** Пользователь прислал четыре замечания по кнопкам темы Tactile:
резкая светлая полоска по нижним углам обводки, «пухлые» кнопки (стандарт
десктопа: 28px, отступ 12–14px, шрифт 13px Medium 500), Disabled почти не
отличается от обычной кнопки, белой кнопке на белой карточке не хватает объёма.
По весу шрифта пользователь выбрал полную реализацию: нативный слой, ABI и CSS.

**Что сделано.**

- `control_look.dart`: `paintControlBorder` и `paintControlFrame` приняли
  `bottomColor`. Обводка рисуется вертикальным градиентом от верхнего цвета к
  нижнему, поэтому нижняя кромка темнее верхней вместе с углами.
- `button.dart`: свойства `borderBottomColor`, `defaultButtonBorderBottomColor`
  и `minHeight`. Высота темы поднимает кнопку, а `arrangeContentCore` ставит
  контент по центру только тогда, когда высота задана темой: без темы поведение
  прежнее.
- `tactile_theme.dart`: палитра получила `interactiveBottom` (`#F7F8FA`),
  `borderBottom` (чёрный 14%), `defaultButtonBorderBottom`, `disabledFill` (3%),
  `disabledBorder` (6%) и `contactShadow` (12%). Новый `_buttonLook`: градиент
  заливки и контактная тень (offset (0, 1), blur 1.5), у Disabled — пустой look
  без градиента и без тени. Кнопке заданы 28px и padding 12×4, правило CSS
  `button label { font-size: 13px; font-weight: 500; }`.
- Вес шрифта end-to-end: `TextLayoutOptions.fontWeight`,
  `TextRendering.textLayout`/`namedTextLayout`, `Label.fontWeightProperty`,
  CSS `font-weight` (число 1–1000, `normal`, `bold`), поле `font_weight` в
  `DuiTextLayoutOptions` (нативный заголовок и Dart FFI), `SkFontStyle` в
  `create_paragraph`, все вызовы с layout передают вес. ABI поднят 26 → 27,
  библиотека пересобрана.

**Что проверено.**

- Гейт: `dart format` — без изменений; `dart analyze` — без замечаний;
  `dart test` — 1838 проходят, 2 пропущены, падений нет.
- Глазами в окне галереи (фоновая доставка, рабочий стол не трогали): нижняя
  кромка синей кнопки тёмно-синяя, у белой кнопки нижняя кромка темнее верхней,
  белые кнопки получили лёгкий градиент и контактную тень, Disabled без тени с
  полупрозрачным фоном и еле заметной рамкой, кнопки стали 28px с текстом 13px.
  Тёмная тема цела. Окно галереи закрыто, временная проба удалена.
- Проба веса (ширина «Resting» 13px): 400 → 42.28, 500 → 43.77, 700 → 45.58. У
  шрифта этой машины нет начертания 500, поэтому Skia берёт ближайшее: 500
  совпадает по метрикам с 600.

**Что дальше.** `CHANGELOG.md` не тронут: 0.5.0 опубликован, новую версию без
решения пользователя не завожу.

### 2026-12-26 — этап 117: зелёный гейт — буфер обмена на Windows

**Что было.** Полный гейт падал на двух тестах `native_abi_test.dart`
(«formatted clipboard round-trips text, HTML and binary data» и «native backend
works through the public Window clipboard API»): `readClipboardText()` возвращал
null. Тесты помечены тегом `clipboard` и раньше исключались, поэтому падение
списывали на чужой процесс, который держит буфер.

**Причина.** Дело было не в HTML: `readClipboardText()` падал даже тогда, когда
программа писала один `text/plain` через `writeClipboardData`. По исходнику SDL
(`SDL_clipboard.c`, `SDL_windowsclipboard.c`) `SDL_SetClipboardData` сначала
вызывает cleanup прежних данных, а затем бэкенд Windows **синхронно** берёт
новые данные через callback — отложенного рендеринга там нет. Наш
`dui_clipboard_set_data` заполнял карту форматов **после** вызова SDL, а cleanup
карту очищал, поэтому callback возвращал nullptr и `CF_UNICODETEXT` в системный
буфер не попадал. Собственные чтения (`readClipboardData`) шли из карты и
проходили — отсюда и ощущение, что виноват HTML.

**Что сделано** (`native/src/dui_native.cpp`):

- флаг `clipboard_publishing`: cleanup не очищает карту, пока идёт публикация;
- `dui_clipboard_set_data` ставит новые форматы в карту **до** вызова SDL и
  снимает флаг после; при ошибке публикации карта очищается, как раньше.

**Что проверено.**

- Временный пробный тест (удалён после проверки): текст читается после записи
  `text/plain`, `text/plain + text/html`, `text/plain;charset=utf-8`,
  `text/plain + application/xhtml+xml`.
- Все четыре clipboard-теста `native_abi_test.dart` проходят.
- Библиотека пересобрана: `cmake --build native/build --config Release`.
- Полный гейт: `dart format` — без изменений; `dart analyze` — без замечаний;
  `dart test` — 1831 проходит, 2 пропущены, падений нет.

**Что дальше.** `CHANGELOG.md` не тронут: 0.5.0 опубликован, новую версию без
решения пользователя не завожу.

### 2026-12-26 — этап 116: приглушённый текст отключённых контролов

**Что было.** На проверке этапа 115 выяснилось, что текст отключённой кнопки
остаётся полноценно тёмным: `state.enabled` принадлежит самому элементу и не
наследуется от родителя, а тема даёт `Label` постоянный цвет. Пользователь
выбрал решение — класс отключённого контрола, а не наследование состояния вниз
по дереву.

**Что сделано.**

- Ядро: `UIElement.disabledCssClass` (`is-disabled`) и
  `UIElement.applyDisabledClass()`. Сеттер `isEnabled` ведёт класс сам; кнопка и
  строка меню вызывают `applyDisabledClass()`, когда меняется
  `command.canExecute` (кнопка — ещё и в `onMounted`, и в своём сеттере
  `isEnabled`).
- Тема Tactile: правила `.is-disabled label` и `.is-disabled icon` с цветом
  `palette.disabledText`. Отключённая акцентная кнопка теряет класс
  `default-button`, поэтому её текст приглушён, а не белый.
- Тесты: новый `test/disabled_class_test.dart` (5 проверок), в
  `tactile_theme_test.dart` добавлены 2 и уточнена одна. Документация: раздел
  «The text of a control that cannot be used» в `doc/themes.md` и строка в
  `doc/controls.md`.

**Что проверено.**

- Гейт: `dart format` — без изменений; `dart analyze` — без замечаний; полный
  `dart test` — 1829 проходят, 2 пропущены, падают те же два clipboard-теста в
  `native_abi_test.dart`.
- Глазами на временном стенде: у отключённых кнопок (обычной, акцентной,
  outline) и отключённого чипа текст приглушён, у включённых кнопок не
  изменился. Стенд удалён после проверки.
- Aqua и blueprint не затронуты: правил на `is-disabled` у них нет.

**Что дальше.** `CHANGELOG.md` не тронут: 0.5.0 опубликован, новую версию без
решения пользователя не завожу.

### 2026-12-26 — этап 115: проверка глазами и светлый текст акцентной кнопки

**Что было.** Этап 114 закрыл пять проблем прототипа, но картинку глазами никто не
смотрел: smoke проверял числа, а не вид. Пользователь разрешил Computer Use;
окно галереи снималось по `window_ref` (в том числе из-под полноэкранной игры),
рабочий стол и фокус не трогали.

**Что найдено.** На крупных планах всё совпало с задуманным, кроме одного: текст
акцентной кнопки (Default, OK) оставался тёмным. Тема задавала `onAccent` для
чекбокса и бейджа, но не для текста кнопки, а у `Button` нет свойства цвета
текста — тёмный текст на синем `#0070E5` читается плохо.

**Что сделано.**

- Ядро: `Button.defaultButtonCssClass` (`default-button`). Класс держится, пока
  кнопка акцентная (вариант solid) и может быть использована; снимается при
  `isDefault = false`, другом варианте, `isEnabled = false` и при изменении
  `command.canExecute`. Для aqua и blueprint класс инертен: правил на него там
  нет.
- Тема Tactile: `css: CssStyleSheet.parse(...)` с правилами
  `button.default-button label` и `button.default-button icon`, цвет —
  `palette.onAccent` (белый в обеих темах). Правила CSS покрывают стили темы,
  поэтому `Style<Label>` остаётся как есть.
- Тесты: 3 в `default_button_test.dart`, 3 в `tactile_theme_test.dart`.
  Документация: `doc/themes.md`, `doc/controls.md`.

**Что проверено.**

- Гейт: `dart format` — без изменений; `dart analyze` — без замечаний; полный
  `dart test` — 1822 проходят, 2 пропущены, падают те же два clipboard-теста в
  `native_abi_test.dart`.
- Глазами по снимкам окна (без вывода на передний план): радиусы и сглаживание
  углов, градиент и блик акцентной кнопки, почти невидимая рамка карточки,
  колонка 680 по центру окна, кнопки по размеру контента. Tab, доставленный
  фоновым `PostMessage`, даёт чёткое кольцо 3px снаружи границ плюс акцентную
  рамку; клик мышью оставляет только акцентную рамку. Тёмная тема переключается
  на лету. Чекбоксы, свитч и радио сняты на отдельном временном стенде: текст
  стоит по середине высоты заглавных, свитч — капсула.
- Временный стенд `example/probe_checkable.dart` удалён после проверки.

**Что не проверено и что дальше.**

- Текст отключённой кнопки остаётся полноценно тёмным: `state.enabled` берётся у
  самого элемента и не наследуется от родителя, а тема даёт `Label` постоянный
  цвет. Чтобы приглушать текст отключённых контролов, нужно решить — наследовать
  состояние вниз по дереву или заводить класс отключённого контрола.
- `CHANGELOG.md` не тронут: 0.5.0 опубликован, новую версию без решения
  пользователя не завожу.

### 2026-12-25 — этап 113: тема Tactile, шкала отступов, concentric-радиус и тени без обрезки

**Что было.** Пользователь попросил, чтобы тулкит из коробки выглядел цельно и
«дорого» без дизайнера: сетка кратная 4px, вложенные скругления, три уровня
поверхностей вместо десятка цветов, мягкая тень с чёткой границей в 1px, и
обязательно рендеринг, который не обрезает тени. Готовые темы aqua и blueprint
он решил оставить как есть, а новую тему сделать темой по умолчанию. Объём
правок ядра — полный, строгость — assert в debug и округление к шкале в release,
варианты темы — светлая и тёмная.

**Что сделано.**

- Этап 1, шкалы. Новый `lib/src/scale.dart`: `ScaleKind`, `Spacing`
  (4…32, ноль разрешён), `Radii`, `ThemeScale` (`governSpacing` с assert и
  приведением к ближайшему шагу), `shadowReach` и `glowReach`. Поле
  `Theme.scale` и геттер `Theme.allScale`; принуждение включается только темами
  со шкалой, поэтому aqua и blueprint не ограничены ничем. Приведение идёт на
  чтении значения, а не на записи.
- Этап 2, concentric-радиус. `UIElement.cornerRadiusPropertyOf`,
  `contentInsets`, `ambientCornerRadius`, `resolveCornerRadius`: радиус
  ближайшей поверхности минус накопленный инсет, отрицательный результат — ноль.
  Явно заданный программой радиус выигрывает, значение темы уступает. Скругления
  передают `Border`, `Surface` и `Card`, `Dialog`, `Toast`, `TooltipCard`,
  `GroupBox`, `Menu`, `ListBox`.
- Этап 3, отступы как свойства. `paddingProperty` у `Button`, `TextEditor`
  (`TextBox`, `TextArea`) и `ComboBox`, свойство `padding` в CSS для `button`,
  `text-box`, `text-area`, `combo-box`; константы `Chip.closeGap`,
  `Expander.headerGap`, `GroupBox.headerMargin`, `StatusBar.iconGap`,
  `TabControl.headerGap` переведены на сетку; контейнеры (`StackPanel`, `Box`,
  `ItemsControl`, `WrapPanel`, `UniformGrid`) приводятся к шкале на чтении.
- Этап 4, тени не режутся. Хук `UIElement.paintReach` (своя тень и ореол
  фокуса), `subtreePaintMargin` с кэшем и инвалидацией до корня,
  `ControlLookMixin.paintReach`, явные тени `Slider`, `Switch` и
  `SplitViewBase`; повреждённая область окна, отсечение кадра и клип тостов
  строятся из этих чисел. В `native/src/dui_native.cpp` spread тени переведён в
  device-единицы, а альфа тени умножается на непрозрачность краски.
- Этап 5, тема Tactile. `lib/src/tactile_theme.dart`: палитра `TactilePalette`
  (три поверхности), `tactileLightTheme`, `tactileDarkTheme`,
  `tactileTheme({required bool isDark})`, токены поверхностей, текста, границы,
  акцента и тени; стили для всех контролов тулкита. Тема по умолчанию в
  `Application` и в `runApp`; галерея `example/native_tactile_theme.dart`.
- Конструкторы `Border`, `GroupBox`, `PickerField` и `DataGrid` перестали
  записывать локальные значения, когда программа их не называет: локальный слой
  сильнее темы, и тема не могла до них дотянуться. Значения по умолчанию
  совпадают с прежними.

**Что проверено.**

- `dart analyze` — без замечаний; `dart format` — без изменений.
- Полный прогон `dart test --exclude-tags clipboard,native` — 1675 тестов,
  все проходят.
- Новые тесты: `scale_test.dart` (16), `concentric_radius_test.dart` (11),
  `spacing_properties_test.dart` (19), `shadow_reach_test.dart` (15),
  `tactile_theme_test.dart` (10). Тест на отсечение проверен на то, что он
  действительно ловит отсутствие учёта поддерева.

**Что не проверено и что дальше.**

- Нативной библиотеки в рабочей копии нет, поэтому правки
  `native/src/dui_native.cpp` не скомпилированы и не проверены запуском, а
  `example/native_tactile_theme.dart` и его `--smoke` не запускались.
- `CHANGELOG.md` не тронут: 0.5.0 уже опубликован, новую версию без решения
  пользователя не завожу.
- Описано в `doc/themes.md`: шкала темы, concentric-радиус, тени без обрезки,
  тема Tactile и тема по умолчанию.

### 2026-12-25 — этап 112: масштаб 200 % на Windows после слияния

**Что было.** После слияния с `origin/main` окно на экране 200 % стало
рисоваться в 100 %: «DUI — Dialog» с контентом 520×380 открывался размером
524×440 пикселей вместо 1044×820. На Fedora (Wayland) модель масштаба работала
так, как задумано.

**Что сделано.**

- Причина. Коммит `25e3ccd` «fix: draw the windows at the scale of the display
  they stand on» заменил модель масштаба: `window_content_scale()` стал равен
  плотности пикселей окна, а размеры контента пошли в SDL как единицы окна.
  На Wayland плотность равна масштабу буфера, который даёт композитор,
  поэтому там всё правильно. На Windows SDL отдаёт размер окна в пикселях
  (плотность всегда 1) и сообщает масштаб дисплея отдельным числом, поэтому
  контент рисовался с масштабом 1.
- Модель. Масштаб контента — большее из плотности пикселей окна и масштаба
  дисплея, на котором стоит окно. Система, которая сама масштабирует буфер
  окна, говорит плотностью; система, которая буфер не трогает, говорит
  масштабом дисплея.
- Пересчёт единиц. Вернулись `window_units_to_content()` и
  `content_to_window_units()` и все места, которые их звали: создание окна,
  `dui_window_set_size`, живой ресайз, `keep_content_size`, размер контента в
  событиях ресайза и смены дисплея, координаты указателя и колеса, область
  ввода текста. ABI не менялся (26).

**Что проверено.**

- Проба: окно с контентом 520×380 на экране 200 % — `physical 1040x760`,
  `displayScale 2.0`, `pixelDensity 1.0`, `contentScale 2.0`.
- Рабочий стол: «DUI — Dialog» снова 1044×820 и рисуется в 200 %; клик по
  кнопке открывает диалог, ответ «No» приходит в строку состояния
  («The answer is no.»); ресайз до 900×700 перекладывает контент без дыр.
- `test/native_scale_test.dart` переписан под новую модель: масштаб контента
  не меньше плотности пикселей.
- Гейт: `dart analyze` без замечаний; формат — 387 файлов, 0 изменённых;
  обычных тестов 1604, нативных 122 (2 пропущенных: на машине один дисплей);
  смоук «Блокнота» проходит.

**Что дальше.** На Fedora (Wayland) правку не проверял: на этой машине только
Windows. Там плотность равна масштабу буфера, поэтому масштаб контента
измениться не должен, но проверку стоит сделать пользователю. Записи в
`CHANGELOG.md` нет: 0.5.0 уже опубликован, новую версию без решения
пользователя не заводил.

### 2026-12-25 — этап 111: пиксели окна, лаг прокрутки и направление колеса

**Что было.** Пользователь сообщил о трёх дефектах «Блокнота»:

- отрисовка идёт с артефактами, особенно после ресайза окна и активации
  элементов;
- перетаскивание полосы прокрутки мышью на длинном тексте даёт лаг: текст
  отстаёт от мыши, а полоса — от мыши;
- прокрутка внутри текстового поля не учитывает настройку системы
  (естественная или обратная).

**Что сделано.**

- Артефакты отрисовки. На `SDL_EVENT_WINDOW_EXPOSED` native-слой помечал
  поверхность окна устаревшей, а `ensure_surface()` заливал поверхность
  целиком: слой над native рисовал только изменившуюся область, а всё
  остальное окна было залито цветом фона. Теперь устаревшая поверхность
  сохраняет свои пиксели, а необходимость покрасить окно целиком
  сообщается результатом `dui_window_begin_frame` (значение 2), и слой над
  native красит окно целиком по этому сигналу. ABI 25.
- Прокрутка текста. `TextView.scrollTo()` и обработчик полосы прокрутки звали
  `invalidateMeasure()` и `invalidateArrange()`, а это — раскладка и
  перерисовка всего окна на каждый шаг перетаскивания. Теперь прокрутка
  перекладывает только строки видимой области и портит только текст, который
  она показывает. `ScrollViewer` оставлен как был: его содержимое зависит от
  раскладки.
- Направление колеса. GNOME/mutter применяет настройку `natural-scroll` на
  уровне libinput: ось колеса устройства инвертируется, и значение приходит
  уже перевёрнутым. SDL помечает такое колесо как `SDL_MOUSEWHEEL_FLIPPED`, а
  native-слой брал эту пометку за знак «значение надо вернуть обратно» и
  умножал дельту на −1 — то есть отменял инверсию, которую сделала система.
  Теперь дельта приходит такой, какой её даёт платформа, и прокрутка следует
  настройке системы. ABI 26.

**Что проверено.**

- `test/native_window_damage_test.dart`: кнопка вверху окна сохраняет свои
  пиксели после expose системы (на прежнем поведении тест падает).
- `test/text_view_test.dart`: прокрутка длинного текста не перекладывает окно
  заново, перетаскивание полосы — тоже, а прокрутка портит только текст.
- `test/native_scroll_direction_test.dart`: колесо с признаком `FLIPPED`
  доходит до окна со своим знаком (на прежнем поведении — с обратным).
- Проверка пользователем в «Блокноте»: тачпад ведёт текст за пальцами, колесо
  идёт так, как настроено в системе.
- Гейт: `dart analyze` без замечаний; формат — 387 файлов, 0 изменённых;
  обычных тестов 1602, нативных 122 (1 пропущен), тестов буфера обмена 4;
  смоуки полосы прокрутки и тоста проходят.

**Что дальше.** Пакет 0.5.0 опубликован на pub.dev: сервер принял загрузку
(«Successfully uploaded https://pub.dev/packages/duix version 0.5.0»), и через
несколько минут версия стала доступной. GPU-путь на macOS и Linux не
запускался: в CI нет драйвера Vulkan. Визуальная проверка артефактов
отрисовки при масштабе 200 % остаётся за пользователем: снимок экрана в
сессии GNOME/Wayland недоступен отсюда.

### 2026-12-24 — этап 111 (локальная ветка): ресайз окна не оставляет дыр в рендеринге

**Что было.** Пользователь сообщил: ресайз окна приводит к «отложенному»
рендерингу — после ресайза окно дорисовывается, только если провести по нему
курсором. В `example/native_dialog.dart` окно становилось пустым, в
`example/native_data_grid.dart` моргала часть виджетов таблицы.

**Что сделано.**

- Найдено: нативная часть и слой Dart расходились в том, что рисовать. Нативная
  часть пересоздаёт поверхность окна, когда меняется размер его пикселей, и
  чистит её, когда система забрала пиксели окна, — то есть рисует весь кадр. А
  слой Dart оставляет элементы вне повреждённой области нерисованными
  (`UIElement.render` сверяется с `frameDamage`). После ресайза поверхность новая
  и пустая, а Dart рисует только свою область: остальное остаётся фоном, пока
  что-то не повредит эти элементы (наведение мыши).
- Локально был добавлен свой способ сказать слою Dart, что кадр рисует всё окно
  (`dui_window_frame_paints_whole_window`, `Window.paintWholeFrame()`, ABI 25).
  При слиянии с `origin/main` 25.12.2026 оставлен механизм основной ветки:
  `dui_window_begin_frame` возвращает 2, а слой Dart зовёт
  `Window.paintWholeWindow()`. Свой способ убран, ABI остался 26, тесты
  переписаны под механизм основной ветки.
- `Window.resize()` и `Window.updateDevicePixelRatio()` добавляют полное
  повреждение: размер окна и масштаб дисплея меняют положение всех элементов.
- Нативная часть: после `present()` поверхность окна следует за поверхностью GPU
  (swapchain мог быть пересоздан в `refit()`), а `ensure_surface` сверяет, что
  поверхность окна — это поверхность GPU.
- Тесты: `test/native_display_test.dart` — кадр сообщает, что должен рисовать всё
  окно (кадр с областью, кадр без области, кадр после ресайза);
  `test/paint_damage_test.dart` — смена размера окна повреждает всё окно, а кадр
  с `paintWholeWindow()` рисует все элементы.

**Что проверено.**

- «DUI — Dialog» и «DUI — таблица» на локальной сборке до слияния: после
  разворачивания окна нарисовано всё, дыр нет.
- Гейт после слияния: `dart analyze` без замечаний; формат — 387 файлов,
  0 изменённых; обычных тестов 1604; нативных 122 зелёных, 2 пропущенных
  (на машине один дисплей); смоук «Блокнота» проходит.

**Что дальше.** Слияние с `origin/main` завершено локально и не отправлено.

### 2026-12-24 — этап 110: окно больше экрана не раздувается и не ломает рендеринг

**Что было.** Пользователь сообщил: если на экране 100 % растянуть окно до
размеров больше экрана 200 % и перетащить на экран 200 %, рендеринг ломается —
чёрные блоки, артефакты, мигание, постоянная перерисовка. Программный перенос
окна и окно на двух дисплеях дефект не воспроизводили.

**Что сделано.**

- Найдено: `SDL_GetWindowDisplayScale` для окна на двух дисплеях отдаёт
  смешанный масштаб (наблюдалось 2.74), а `SDL_GetWindowPixelDensity` —
  смешанную плотность. `keep_content_size()` считал по ним новый размер, и
  окно раздувалось: «Блокнот» доходил до 21999×14690 px, потом сжимался до
  11011×7351 px. Теперь `window_display_scale()` берёт масштаб дисплея,
  которому принадлежит окно (`SDL_GetDisplayForWindow` +
  `SDL_GetDisplayContentScale`), а `window_pixel_density()` измеряет отношение
  пикселей окна к его единицам.
- Окно не гонится за собственным изменением размера: `keep_content_size()`
  запоминает место и размер окна после пересчёта (`kept_*`), и пока окно стоит
  там же, новая смена масштаба не вызывает ещё один пересчёт. Если размер окна
  изменила система вместе с масштабом (пользователь растянул окно, либо окно
  только что пересчитало себя), окно принимает размер системы и не отнимает
  его.
- GPU-путь: expose больше не пересоздаёт swapchain и поверхность Skia. Раньше
  каждый expose при перетаскивании (88 кадров за 1,9 с) пересоздавал swapchain
  и поверхность, то есть терял пиксели кадра и показывал неинициализированные
  изображения. Теперь expose только помечает окно на полную перерисовку.
- GPU-путь: swapchain берёт размер в пределах `minImageExtent` и
  `maxImageExtent`, поверхность Skia создаётся в размере swapchain, а при
  `OUT_OF_DATE` в `present()` пересоздаются и swapchain, и поверхность с
  сохранением пикселей (`refit`). Если размеры всё же разошлись, изображение
  swapchain очищается перед копированием.
- Тест `test/native_display_test.dart`: окно 2200×1300 единиц контента трижды
  переезжает на другой дисплей и обратно, размер контента держится, пиксели не
  выходят за пределы `content × scale`.
- ABI не менялся (24).

**Что проверено.**

- Настоящее перетаскивание мышью окна 2200×1300 px с экрана 100 % на экран
  200 %: окно становится 4390×2568 px при масштабе 2.00, после перетаскивания
  кадры прекращаются, снимок чистый, диагностика GPU молчит.
- Внешнее изменение размера окна на двух дисплеях (раньше — 21999×14690 px):
  теперь 2196×1240 px на экране 100 % и 3854×2568 px на экране 200 %, четыре
  живых кадра, размер не гуляет.
- «Блокнот» после переноса на экран 200 %: полоса вкладок, меню и строка
  состояния на месте, чёрных блоков нет, CPU 0,09 с за 4 с.
- Гейт: нативных 119 зелёных, 1 пропущен; обычных 1599; `dart analyze` без
  замечаний; формат — 384 файла и 0 изменённых; смоук «Блокнота» проходит.

**Что дальше.** Публикация 0.4.0 по-прежнему ждёт пересборки дистрибуции.
GPU-путь на macOS и Linux не запускался: в CI нет драйвера Vulkan. Живое
перетаскивание по-прежнему перерисовывает окно на каждый шаг мыши, потому что
система присылает expose; при желании это можно свести к перерисовке по
изменению пикселей.

### 2026-12-24 — этап 109: окно сохраняет размер контента при смене масштаба дисплея

**Что было.** Этап 108 вернул смену монитора, но окно сохраняло размер в
пикселях. При переносе с экрана 200 % на экран 100 % контента становилось
вдвое больше по каждой оси: окно 400×300 единиц контента оставалось 800×600 px
и выглядело вчетверо больше по площади. Пользователь указал на это и выбрал
поведение «сохранять размер контента».

**Что сделано.**

- `DuiWindow` помнит размер контента (`content_width`, `content_height`); он
  обновляется в `dui_window_begin_frame` и в `dui_window_set_size`.
- `ensure_surface` сравнивает масштаб окна с масштабом прошлого кадра. Когда
  масштаб изменился, `keep_content_size()` переводит окно системы в размер
  `content_to_window_units(content)`, то есть размер пикселей подстраивается
  под новый масштаб. Полноэкранное окно не трогается.
- Событие `DUI_EVENT_DISPLAY_CHANGED` несёт сохранённый размер контента, а не
  размер окна на новом дисплее; Dart-слой больше не пересчитывает размер
  контента по метрикам.
- Первая версия ждала события смены дисплея, но трассировка показала гонку:
  кадр может быть нарисован на новом масштабе раньше, чем придёт событие, и
  тогда размер контента уже «раздут». Поэтому окно читает масштаб само и не
  зависит от порядка событий. Тест сверяет `windowId` события, потому что в
  очереди системы могут остаться события окна, которого уже нет.
- ABI не менялся (24).

**Что проверено.** Нативный набор на GPU: 118 зелёных, 1 пропущен (потеря
устройства без `DUIX_GPU_FAKE_LOSS`). `test/native_display_test.dart` на машине
с двумя мониторами: окно 320×240 единиц контента переезжает на экран 100 % и
обратно, размер контента сохраняется, пиксель в начале окна — цвет кадра,
путь окна не меняется. Проба: на экране 200 % окно 800×600 px, на экране
100 % — 400×300 px при том же контенте 400×300. Обычные тесты — 1599,
`dart analyze` без замечаний, формат — 384 файла и 0 изменённых, смоук
«Блокнота» проходит.

**Что дальше.** Публикация 0.4.0 по-прежнему ждёт пересборки дистрибуции.
GPU-путь на macOS и Linux не запускался: в CI нет драйвера Vulkan.

### 2026-12-21 — этап 108: смена монитора и вывод на несколько дисплеев (ABI 24)

**Что было.** Смена монитора откладывалась: на машине был один дисплей.
Пользователь подключил второй монитор (3440×1440, масштаб 1; у основного
3840×2400, масштаб 2) и попросил вернуться к пункту. Разведка показала пробелы:
`translate_event` превращал события дисплея в `DUI_EVENT_NONE`, в ABI не было
способа перевести окно на другой монитор, а `present` не обрабатывал
`VK_ERROR_SURFACE_LOST_KHR`.

**Что сделано.**

- `dui_host_display_count`, `dui_host_display_bounds`,
  `dui_window_set_position`, `dui_window_get_position` и
  `dui_window_get_display` — ABI 24; `dui_abi_version()` = 24,
  `NativeBindings.expectedAbiVersion = 24`. Дисплеи нумеруются в том порядке,
  в котором их отдаёт SDL.
- Новое событие `DUI_EVENT_DISPLAY_CHANGED = 11`: окно перешло на другой
  дисплей или дисплей системы изменился. Окно помечается «поверхность
  устарела»: следующий кадр пересоздаёт swapchain и поверхность даже при том
  же размере пикселей и красит всё окно. Событие `SDL_EVENT_WINDOW_EXPOSED`
  поверхность помечает, но кадра не просит — иначе ресайз рисовал бы два
  кадра.
- Vulkan: `Window::surface_lost()` и `Window::rebuild_surface()`.
  `VK_ERROR_SURFACE_LOST_KHR` в `vkAcquireNextImageKHR` и `vkQueuePresentKHR`
  больше не роняет окно: поверхность создаётся заново на следующем кадре, а
  окно, которое не смогло её создать, уходит на растр.
- Dart: `SdlSkiaHost.setPosition`, `positionOf`, `displayOf`, `displayCount`,
  `displayBounds`; событие 11 обновляет размер контента окна и просит кадр.

**Что проверено.** Нативный набор на GPU: 118 зелёных, 1 пропущен (потеря
устройства без `DUIX_GPU_FAKE_LOSS`). `test/native_display_test.dart` на
машине с двумя мониторами: окно переезжает на второй дисплей и обратно,
пиксель в начале окна — цвет кадра, путь окна не меняется (дискретная
NVIDIA). В первом прогоне второй монитор был недоступен, и тест пропустился.
Обычные тесты — 1599, `dart analyze` без замечаний, формат — 384 файла и
0 изменённых, смоук «Блокнота» проходит.

**Что дальше.** Публикация 0.4.0 по-прежнему ждёт пересборки дистрибуции.
GPU-путь на macOS и Linux не запускался: в CI нет драйвера Vulkan.

### 2026-12-21 — прогон CI: библиотеки трёх платформ с GPU-путём и ABI 23

**Что было.** Прогон `50687338817` на `e1f462b` собрал библиотеки трёх платформ
с ABI 23, но шаг Test в `Native (ubuntu-24.04)` упал: тест полноэкранного режима
ждал флага `SDL_WINDOW_FULLSCREEN`, а `xvfb` без оконного менеджера принимает
вызов и окно полноэкранным не делает. Общий вывод прогона при этом был success:
у задачи Native стоит `continue-on-error: true`, поэтому смотреть надо по шагам
задачи.

**Что сделано.** Тест полноэкранного режима переживает систему, которая не
делает окно полноэкранным: он печатает причину и выходит. На Windows тест
по-прежнему проходит весь путь — кадр в полноэкранном режиме и кадр после
возврата.

**Что проверено.** Прогон `50688988152` на `fa2a8e7`: `Native (windows-latest)`,
`Native (ubuntu-24.04)` и `Native (macos-15)` — все три успешны, шаг Test в Linux
зелёный. Локально: анализатор и формат чистые, нативный набор — 116 зелёных на
GPU.

**Что дальше.** Библиотеки трёх платформ с GPU-путём и ABI 23 лежат в артефактах
прогона; дистрибуцию 0.4.0 надо пересобрать из них. GPU-путь на macOS и Linux
по-прежнему не запускался: в CI нет драйвера Vulkan, и окна уходят на растр.
Смена монитора вернулась в работу: на машине теперь два дисплея — основной
1920×1200 и второй 3440×1440.

### 2026-12-21 — этап 107: полноэкранный режим

**Что было.** В ABI и в Dart полноэкранного режима не было, поэтому «выход из
полноэкранного режима» из списка непроверенных пунктов проверять было не на чем:
пользователь выбрал добавить режим в ABI.

**Что сделано.** `dui_window_set_fullscreen(window, enabled)` и
`dui_window_is_fullscreen(window)` — ABI 23. Размер пикселей окна меняется с
режимом, поэтому поверхность окна делается заново на следующем кадре, а кадр
красит всё окно; путь окна не меняется. В Dart: `SdlSkiaHost.setFullscreen` и
`SdlSkiaHost.isFullscreen`, `NativeBindings.expectedAbiVersion = 23`.

Тест `native_fullscreen_test.dart`: окно показывается первым кадром, уходит в
полноэкранный режим, рисует кадр там, возвращается к прежнему размеру и рисует
кадр снова; пиксель в начале окна каждый раз цвета кадра, путь окна не
меняется.

**Что проверено.** Тест полноэкранного режима зелёный на GPU и на растре.
Нативные тесты — 116 зелёных на обоих путях (тест потери пропущен без
переменной), изолированный тест потери на этой сборке снова проходит: «the
device was lost on purpose» → «the lost device was thrown away» → «the windows
came back to the GPU». Обычные тесты — 1599, `dart analyze` без замечаний,
формат — 383 файла и 0 изменённых, смоуки пяти примеров проходят,
`python tools/release_check.py` говорит, что native-часть и Dart-часть обе на
ABI 23.

**Что дальше.** Смена монитора отложена: на машине один дисплей 1920×1200.
macOS и Linux на машине с драйвером Vulkan не проверены. Публикация 0.4.0
отложена: пакет собран до этапов 101–107 и его надо пересобрать.

### 2026-12-21 — этап 106: несколько окон и возврат на GPU после потери устройства

**Что было.** Из четырёх непроверенных пунктов после этапа 105 на этой машине
проверялись два: несколько окон на одном устройстве и потеря устройства. Откат
на растр был написан в этапе 102, но ни разу не срабатывал, а устройство после
потери не пересоздавалось.

**Что сделано.** Модуль GPU: `Window::release_lost()` сбрасывает поверхности
Skia, swapchain и объекты очереди потерянного устройства; `Window::revive(width,
height)` привязывает окно к устройству процесса и делает swapchain и поверхность
заново; `drop_lost_device()` выбрасывает потерянное устройство — контекст
отказывается от ресурсов через `abandonContext()`, аллокатор памяти уходит
раньше устройства; `device_lost()` говорит, что устройство процесса потеряно и
его никто не поднял.

Нативный слой: `recover_gpu(host)` — все окна хоста сбрасывают рисунки на GPU,
устройство выбрасывается, каждое окно привязывается к новому, а окно, которое не
смогло, уходит на растр. Вызывается из `ensure_surface`, когда окно видит
потерю, и при создании окна, если устройство процесса потеряно и никто его не
поднял.

Хук `DUIX_GPU_FAKE_LOSS=<кадры>`: устройство сообщает о потере после указанного
числа кадров, один раз за процесс, — так потерю видно из теста.

Тесты: `native_gpu_path_test.dart` — два окна одного хоста (родитель и
дочернее) рисуют на одном устройстве, у каждого свой цвет; а
`native_gpu_loss_test.dart` — окна возвращаются на GPU после потери, тест
пропускается без переменной.

**Что проверено.** Изолированный тест потери: «the device was lost on purpose»
→ «the lost device was thrown away» → «the windows came back to the GPU», оба
окна на GPU, пиксели верные. Стресс-прогон: весь нативный набор с
`DUIX_GPU_FAKE_LOSS=3` — 116 тестов зелёные, все окна остались на GPU. Первый
стресс-прогон нашёл дыру: окно с потерянным устройством закрывали раньше
следующего кадра, устройство оставалось потерянным навсегда, и новые окна молча
уходили на растр; исправлено проверкой при создании окна. Чистые прогоны: 115
зелёных на GPU и на растре (тест потери пропущен без переменной), обычные —
1599, анализатор и формат чистые, смоуки пяти примеров проходят.

**Что дальше.** Этап 107: полноэкранный режим в ABI 23. Смена монитора
отложена: на машине один дисплей. macOS и Linux на машине с драйвером Vulkan не
проверены.

### 2026-12-21 — этап 105: проверяемость GPU-пути

**Что было.** Проба области повреждения из этапа 104 лежала в `build/tmp` и в
набор тестов не входила: на растровом пути поверхность копит рисование вне
области, поэтому одна проверка на оба пути не подходит. Путь окна выбирался
только переменной окружения `DUIX_GPU`, а узнать, каким путём рисует окно, было
нечем.

**Что сделано.** Путь стал частью ABI 22. `dui_host_set_gpu_enabled(host,
enabled)` отвечает за окна, которые будут созданы дальше: уже открытые окна
сохраняют свой путь, потому что окно системы создано под один путь и заново его
под окном вызывающего не создать. `dui_window_is_gpu(window)` отдаёт, рисует ли
окно кадры на GPU. `dui_host_create` берёт ответ из окружения, а вызов может его
заменить. В Dart: `NativeBindings.expectedAbiVersion = 22`,
`SdlSkiaHost.setGpuEnabled`, `SdlSkiaHost.isGpuWindow`, поле `gpu` в
`NativeWindowDiagnostics` (в `toString()` — `path=gpu|raster`).

Нативный тест `test/native_gpu_path_test.dart` проверяет, что переключатель
выбирает путь следующих окон и не меняет путь открытого, и что кадр с
повреждённой областью на GPU не меняет пиксели за пределами области. Внутри
области пиксели тоже не меняются: область очищается и рисуется заново, поэтому
шесть кадров с одной и той же картинкой оставляют окно таким, каким его оставил
первый кадр.

**Что проверено.** Тест ловит регрессию: без обрезки по области в
`dui_window_begin_frame` вне области меняется 382 816 пикселей, с обрезкой — 0.
Нативные тесты — 114 зелёные на GPU и на растре, обычные — 1599, `dart analyze`
без замечаний, формат — 381 файл и 0 изменённых, смоуки пяти примеров
проходят.

**Что дальше.** Проверить прогон CI `50680297227` (native на трёх ОС); macOS и
Linux на машине с драйвером Vulkan не проверены. Тени на GPU рисуются в полном
размере, а не в четверть, как на растре. Публикация 0.4.0 отложена: пакет
собран до этапов 101–105 и его надо пересобрать.

### 2026-12-21 — этап 104: кадр с повреждённой областью на GPU

**Что было.** После этапов 102–103 при наведении мыши на виджеты появлялись
осветлённые полосы, а темы и вуаль рисовались криво.

**Причина.** Растровый путь копирует в текстуру окна только повреждённую
область, поэтому рисование за её пределами на экран не попадает. GPU-путь
выводит всю поверхность окна, а кадр с частичным повреждением рисует всё
дерево контролов без обрезки: полупрозрачные тени, ореолы и вуаль
накладывались поверх пикселей прошлого кадра и светлели с каждым кадром.

**Что сделано.** На GPU-пути кадр с повреждённой областью обрезается по этой
области (`clipRect` в `dui_window_begin_frame`), поэтому за пределами области
пиксели не меняются. Растровый путь не тронут: он и раньше не показывал то,
что нарисовано вне области.

**Что проверено.** Проба: полный кадр, затем шесть кадров с маленькой областью
повреждения, каждый рисует фигуру с тенью и вуаль на всё окно. До исправления
вне области менялось 382 816 пикселей, после — 0. Пиксель вуали на GPU —
`0xFFB3CBEC`, то есть ровно один слой смешивания. Нативные тесты (112) зелёные
на обоих путях, смоуки «Блокнота», вкладок, диалога и тем Blueprint и Aqua
проходят.

**Что дальше.** Проверить то же на примерах с наведением мыши; прогон CI
`50680297227` (native на трёх ОС) ещё идёт. Проба лежит в
`build/tmp/damage_probe.dart` и в набор тестов не входит: на растровом пути
поверхность копит рисование вне области, и одна проверка на оба пути не
подходит.

### 2026-12-20 — этап 103: сборка Skia с Vulkan, CI и документация

**Что было.** Этап 102 дал GPU-путь в нативной библиотеке, но
`tools/bootstrap_native.py` собирал Skia без Ganesh и Vulkan, поэтому обычная
сборка duix получала заглушку GPU-пути. Вдобавок CMake хранил в кэше старый
ответ проверки и не находил Vulkan в пересобранной Skia.

**Что сделано.**

- `tools/bootstrap_native.py` собирает SDL с `-DSDL_VULKAN=ON`, а Skia с
  `skia_enable_ganesh=true` и `skia_use_vulkan=true`; остальные бэкенды Ganesh
  выключены, а библиотеки кодеков и управления цветом передаются в линковку,
  когда сборка их производит.
- CMake сбрасывает ответ проверки Vulkan перед каждым конфигурированием, так
  что пересобранная на месте Skia не оставляет библиотеку без GPU-пути.
- Окно, которое не создаётся с флагом Vulkan, создаётся заново без него:
  машина без Vulkan не теряет окно.
- README, `doc/deployment.md` и CHANGELOG 0.4.0 рассказывают про GPU-путь,
  `DUIX_GPU=0` и `DUIX_GPU_VERBOSE=1`.

**Что проверено.** Полный `python tools/bootstrap_native.py --smoke
--diagnostics` на Windows: SDL, Skia с Vulkan (923 шага сборки), нативная
библиотека и смоук проходят; после переконфигурирования CMake находит Vulkan в
Skia и собирает GPU-путь. Нативные тесты (112) зелёные на GPU и на растровом
откате основной сборки, смоук проходит, `python tools/package.py --check-only`
отвечает «Runtime dependency check passed», а `vulkan-1.dll` в импортах
библиотеки нет — SDL грузит её сам.

**Что дальше.** Пересобрать библиотеки Linux x64 и macOS arm64 в CI с новой
Skia; проверить macOS (MoltenVK) и Linux; потеря устройства и смена монитора.
Публикация 0.4.0 отложена владельцем проекта.

### 2026-12-20 — этап 102: вывод кадра в окно через Ganesh на Vulkan

**Что было.** Проба вывода кадра в окно показала, что GPU-путь рисует кадр
примерно в 15 раз быстрее растрового, но сам рендер duix оставался растровым:
поверхность окна — `SkSurfaces::Raster`, кадр копировался в потоковую текстуру
SDL и выводился через рендерер SDL. П. 31 §4 и правило §5 запрещали GPU backend
на ближайших этапах.

**Что сделано.**

- Добавлен модуль GPU-пути (`native/src/dui_gpu.h`,
  `native/src/dui_gpu_vulkan.cpp`, `native/src/dui_gpu_stub.cpp`). Устройство
  Vulkan и контекст Ganesh общие для всех окон процесса и живут до конца
  процесса; у каждого окна свои поверхность, swapchain и синхронизация.
- Окно, которому разрешён GPU, создаётся с флагом `SDL_WINDOW_VULKAN`, а его
  пиксели живут в поверхности GPU, которая сохраняется между кадрами: кадр,
  который рисует только изменившуюся область, не теряет остальные пиксели.
  Present переносит всю поверхность в образ swapchain и выводит его.
- Откат на растр встроен: `DUIX_GPU=0` оставляет все окна на растровом пути;
  окно возвращается на растр, когда устройство потеряно или swapchain не
  создаётся; сборка со Skia без Vulkan получает заглушку GPU-пути.
- Пути, которые работают с пикселями окна напрямую (полупрозрачная заливка,
  масштабированный блит картинки кэша, маски текста, уменьшенная тень), на GPU
  не используются: их заменяет Skia. Кэш фигур на GPU живёт на видеокарте.
  Чтение пикселей окна идёт через Skia.
- CMake проверяет, что Skia собрана с Ganesh на Vulkan, и без неё собирает
  библиотеку без GPU-пути.

**Что проверено.** Нативные тесты (112) зелёные и на GPU-пути, и на растровом
откате той же библиотеки; смоуки «Блокнота», вкладок и диалога проходят на
GPU (диалог проверяет два окна на одном устройстве). Смена размера окна
800×600 → 1000×700 → 400×300 → 1280×960 → 640×480: все кадры выведены, пиксели
читаются. Замер кадра (40 скруглённых прямоугольников с тенью, 30
полупрозрачных прямоугольников, 30 строк текста, окно 1600×1200 пикселей,
60 кадров): растр — 61,2 мс и 16,3 кадра в секунду, GPU — 26,3 мс в среднем и
16,6 мс по медиане, то есть 37,9 кадра в секунду с ограничением по
вертикальной синхронизации. Образцы пикселей совпадают с растром, полный хэш
кадра отличается: тени и текст на GPU рисуются иначе. Гейт: анализатор чист,
форматирование чистое, 1599 обычных тестов зелёные.

**Что дальше.** Сборка Skia с Vulkan в `tools/bootstrap_native.py`, CI и
дистрибуция (этап 103); переписать п. 31 §4 и правило §5; проверить macOS
(MoltenVK) и Linux; потеря устройства, смена монитора и несколько окон
проверены только на Windows.

### 2026-12-20 — этап 101: поверхность окна в RGBA и тень полупрозрачной фигуры

**Что было.** Проба вывода кадра в окно (Ganesh + Vulkan, без правок рендера)
показала, что текущий растровый путь duix на окне 1600×1200 пикселей рисует
кадр около 85 мс, то есть около 11 кадров в секунду, а GPU-путь — около
1 мс. При разборе выяснилось, что поверхность окна — BGRA, а Skia
растеризует в BGRA примерно вдвое дольше, чем в RGBA. Вместе с этим упал
нативный тест тени: кэш фигур рисовал полупрозрачную фигуру в картинку при
полной непрозрачности, поэтому тень под телом пропадала, и тест проходил
только из-за разницы в одну единицу при смешивании в BGRA.

**Что сделано.**

- Поверхность окна и потоковая текстура SDL переведены на RGBA
  (`kRGBA_8888_SkColorType`, `SDL_PIXELFORMAT_RGBA32`).
- Быстрые пути работы с пикселями (чтение пикселей, полупрозрачная заливка,
  масштабированный блит картинки кэша, смешивание маски текста) больше не
  завязаны на порядок байт: раскладка каналов берётся из цветового типа
  поверхности.
- Кэш фигур не держит полупрозрачную фигуру с тенью или свечением: такая
  фигура рисуется сразу, поэтому тень под телом и вокруг него остаётся на
  месте. Непрозрачные фигуры и фигуры без тени и свечения по-прежнему берут
  картинку из кэша.

**Что проверено.** Замер кадра duix (40 скруглённых прямоугольников с тенью,
30 полупрозрачных прямоугольников, 30 строк текста, окно 1600×1200 пикселей,
60 кадров, по три прогона): BGRA — около 107 мс и 9,4 кадра в секунду,
RGBA — около 48 мс и 20,8 кадра в секунду. Пиксель под полупрозрачным
синим телом — `0xFF9AC2F2`, каналы на месте. Тень под полупрозрачной фигурой
с кэшем и без кэша даёт одинаковый пиксель. Гейт: анализатор чист,
форматирование чистое, 1599 обычных и 112 нативных тестов зелёные, смоуки
«Блокнота», вкладок и диалога проходят.

**Что дальше.** Публикация 0.4.0 (п. 34): пакет собран до этих правок.
GPU backend (п. 31 §4): проба сделана, реализация не начата; перед ней нужно
переписать п. 31 §4 и правило §5.

### 2026-12-20 — этап 100: составление текста через IME в `TextView`

**Что было.** `TextView` не обрабатывал `textEditing`, поэтому раскладки
клавиатуры, которые набирают текст через композицию (китайский, японский,
корейский, часть мёртвых клавиш), в нём не работали: набираемый текст не
показывался, а окно кандидатов вставало не у каретки. Обычное поле текста это
умело, а контрол документа — нет (п. 63 §7.1).

**Что сделано.**

- `TextView` обрабатывает `textEditing`. Набираемый текст показывается в месте
  выбора, документ при этом не меняется, а `compositionText`,
  `compositionSelection` и `hasComposition` отдают состояние композиции.
- Текст, который показывает контрол, — это текст документа с набираемым текстом
  в месте выбора. Блоки, диапазоны и объекты переносятся в этот текст:
  набираемый текст принадлежит блоку, который держит каретку, блок, который
  покрыт выбором, уходит вместе с текстом выбора, а всё, что стоит за выбором,
  сдвигается. Диапазон, который покрывает выбор, покрывает и набираемый текст.
- Во время композиции клавиши принадлежат раскладке: `Enter`, `Backspace` и
  стрелки не трогают документ, поэтому подтверждение не вставляет перевод
  строки.
- Композиция снимается, когда приходит подтверждённый текст (он заменяет
  выбор), когда приходит пустое событие `textEditing`, когда контрол теряет
  фокус, когда нажимает указатель и когда документ меняется под ней.
- Вид набираемого текста задают свойства `compositionColor` и
  `compositionUnderlineColor`; выбор и каретка на время композиции не
  рисуются.
- Контрол сообщает окну место каретки (`updateTextInputArea`), поэтому окно
  кандидатов встаёт рядом с ней.

**Что проверено.** Десять тестов в `test/text_view_composition_test.dart`:
показ набираемого текста без изменения документа, замена выбора, подтверждение,
пустое событие, клавиши во время композиции, набираемый текст в блоке каретки,
потеря фокуса, нажатие указателя, контрол только для чтения и место окна
кандидатов. Гейт: анализатор чист, форматирование чистое, обычные и нативные
тесты зелёные, смоуки «Блокнота», текста и диалога проходят.

**Что дальше.** Открытых пунктов в §7.1 не осталось. Дальше — ручные проверки
§7 (живой IME — п. 8, теперь и в `TextView`; чистая машина — п. 11) и публикация
0.4.0 (п. 34).

### 2026-12-20 — этап 99: закрытие страницы и новая страница вкладок

**Что было.** `TabControl` рисовал заголовки сам и не умел ни закрыть страницу,
ни открыть новую, поэтому в примере «Блокнота» полоса вкладок была собрана из
кнопок, а закрытие и создание документа жили в программе (п. 61 §7.1). Набор
`TabView` / `TabBar` / `TabPage` по образцу Adwaita закрывать страницы умеет, а
у простой тетради такой возможности не было.

**Что сделано.**

- У страницы `Tab` есть признак `isClosable`. Контрол рисует крестик в конце
  заголовка такой страницы; клик по крестику закрывает страницу и не выбирает
  её.
- `TabControl.onCloseTab` спрашивает программу перед закрытием: страница с
  несохранёнными изменениями может остаться. `closeTab(tab)` закрывает
  страницу и отвечает, закрылась ли она.
- `TabControl.showNewTabButton` показывает за заголовками кнопку новой
  страницы, а `onNewTab` говорит программе о нажатии.
- Вид крестика и кнопки задают свойства `closeSize`, `closeColor` и
  `newTabColor`; места крестика и кнопки отдают `closeRect(index)` и
  `newTabButtonRect`. Наведение и нажатие считаются отдельно для заголовка,
  крестика и кнопки.
- Дубликат п. 61 в §7.1 убран: в списке осталась одна запись.

**Что проверено.** Четыре новых теста в `test/tab_control_test.dart` (всего 18):
место крестика и его рисунок, закрытие страницы без выбора, вопрос программе и
отказ, кнопка новой страницы. Гейт: анализатор чист, форматирование чистое,
обычные и нативные тесты зелёные, смоуки «Блокнота», вкладок и диалога
проходят.

**Что дальше.** Открытым остаётся п. 63 — составление текста через IME в
`TextView`.

### 2026-12-20 — этап 98: прозрачность текста со спанами своего цвета

**Что было.** Текст одного цвета бледнеет вместе с прозрачностью слоя, а текст
со спанами своего цвета рисовался через Skia и оставался прежним: в затухающем
попапе части текста вели себя по-разному (п. 66 §7.1).

**Что найдено.** Пробы на той же Skia:

- краска по диапазонам (`updateForegroundPaint`) в этой сборке не действует
  вовсе: покрытие маски одинаково при любой краске и при любом режиме
  наложения;
- цвет стиля с нулевой альфой гасит глифы: абзац, где чужие части погашены,
  даёт маску только своего цвета. Сумма масок двух цветов расходится с общей
  маской не больше чем на 16 уровней на 317 пикселях из 25 600 — это края
  соседних глифов;
- цена: строка в 66 символов с пятью цветами — 0,28 мс на шесть масок против
  0,45 мс на отрисовку через Skia. Маска на цвет дешевле отрисовки Skia до
  девяти цветов, поэтому порог поставлен в 12 цветов.

**Что сделано.**

- native: раскладка текста держит маску покрытия глифов на каждый цвет текста
  — на цвет самого текста и на каждый цвет спанов. Абзац каждой маски
  собирается заново с погашенными частями чужих цветов, поэтому раскладка
  текста во всех масках одна и та же. Маски сбрасываются, когда абзац
  пересобирается. Текст, у которого больше 12 цветов или маски которого
  занимают больше 64 МБ, рисуется через Skia.
- native: `dui_text_layout_draw` получил параметр `opacity` — прозрачность
  слоя. Цвет текста и прозрачность слоя приходят отдельно, и прозрачность
  слоя умножается на прозрачность цвета текста и каждого спана. C ABI вырос
  до 21, поэтому библиотеки платформ собираются заново.
- native: запасной путь Skia рисует прозрачность слоя своим слоем
  (`saveLayerAlpha`), а абзац пересобирается при каждой смене цвета текста —
  раньше первый рисунок нового цвета шёл с цветом по умолчанию.
- Dart: `NativeTextLayout.draw` передаёт цвет текста и прозрачность слоя
  отдельно, а не затухший цвет.

**Что проверено.** Новый тест `test/native_text_spans_opacity_test.dart`:
текст со спаном своего цвета рисуется, бледнеет вместе со слоем, ни один пиксель
затухшего кадра не стоит дальше от пустого кадра, чем тот же пиксель
непрозрачного, а текст без спанов бледнеет так же. Без правки тест падает.
Гейт: анализатор чист, форматирование чистое, 1585 обычных тестов и 112 native —
зелёные, смоуки «Блокнота», диалога и комбо-бокса проходят.

**Что дальше.** П. 66 §7.1 закрыт. Открытыми остаются п. 61 (закрытие и новая
страница вкладок) и п. 63 (составление текста через IME в `TextView`).

### 2026-12-17 — этап 97: скорость отрисовки текста и выделения

**Что было.** Пользователь заметил: большой текстовый файл (100 КБ+) с выделенным
блоком текста прокручивается не быстрее 15 кадров в секунду. Проба на документе в
203 889 символов (2500 строк, окно 900×640, масштаб дисплея 2.0, шаг прокрутки
48 px на кадр) дала: без выделения — 52 мс на кадр, с выделенным блоком из 500
строк — 49 мс, с выделенным всем текстом — 188 мс.

**Что найдено.** Кадр разложен по частям нативным бенчмарком на той же Skia и
пробой на Dart:

- прямоугольники выделения (`getRectsForRange`) — 0,7 мс на 32 строки;
- заливка прямоугольников выделения — 92–105 мс на кадр: края прямоугольников
  приходят из мест глифов и не попадают на пиксели экрана, поэтому
  полупрозрачная заливка шла через медленный растр Skia (около 60 нс на
  пиксель); с целыми краями та же заливка занимает 5 мс;
- отрисовка текста видимых строк — 36 мс на 32 строки (1,1 мс на строку):
  сглаженный текст на поверхности N32 идёт через медленный путь Skia, а те же
  глифы в маску A8 — 0,28 мс на строку.

**Что сделано.**

- native: `draw_text_mask` — раскладка текста держит маску покрытия глифов
  (A8, в пикселях экрана) и смешивает её по пикселям окна с цветом и
  прозрачностью текста. Маска сбрасывается, когда абзац пересобирается. Текст
  со спанами своего цвета, текст без букв, канвас с поворотом, наклоном или
  чужим масштабом и клип не-прямоугольник рисуются как раньше.
- native: быстрые заливки и блит больше не пишут за границу поверхности:
  `SkIRect::intersect` оставляет прямоугольник прежним, когда пересечения нет,
  поэтому ответ intersect проверяется, а границы дополнительно ограничиваются
  размером поверхности. Это же убрало падение быстрой заливки у нижней кромки
  окна.
- native: `updateForegroundPaint` получает длину текста в UTF-16, а не в байтах:
  для текста не на латинице это был выход за границу.
- `TextView` привязывает прямоугольники выделения к пикселям экрана.

**Что проверено.** Замеры после: прокрутка без выделения — 15 мс (было 52), с
блоком из 500 строк — 15 мс (было 49), со всем текстом — 16 мс (было 188);
отрисовка текста 32 строк — 2,9 мс при первой отрисовке и 2,1 мс при повторной
(было 36). Пиксели маски совпадают с пикселями Skia для непрозрачного текста
(0 отличающихся пикселей), цветной текст отличается не больше чем на один
уровень. Гейт: анализатор чист, форматирование чистое, 1585 обычных тестов и
111 native — зелёные, смоуки «Блокнота», диалога и комбо-бокса проходят. Новый
тест `test/text_view_selection_pixels_test.dart` ловит регрессию привязки.

**Что дальше.** Побочное следствие: текст одного цвета теперь действительно
бледнеет вместе с прозрачностью слоя — раньше Skia альфу цвета текста
игнорировал. Текст со спанами своего цвета рисуется через Skia и остаётся
прежним, поэтому в затухающем попапе части текста ведут себя по-разному; это
записано в п. 66 §7.1. Маска живёт вместе с раскладкой: `TextLineLayouts`
держит не больше 128 раскладок, то есть около 9 МБ при ширине строки в 1800
пикселей.

### 2026-12-17 — этап 96: скорость отрисовки вуали, теней и анимаций

**Что было.** Пользователь заметил, что фон оверлея при диалогах и анимации с
тенями рисуются с заметным временем, а наведение и нажатие на кнопку в диалоге
«Блокнота» отстают, будто отрисовка не успевает. Замеры на окне 900×640 при
масштабе дисплея 2.0: кадр без диалога — 16 мс (потолок вертикальной
синхронизации), кадр с открытым диалогом — 150 мс, анимированная тень — 43 мс,
анимация попапа — до 56 мс.

**Что найдено.** Нативный бенчмарк на той же Skia (окно 1800×1280):

- полупрозрачная заливка прямоугольника на всё окно — 140–160 мс (около 60 нс
  на пиксель), непрозрачная заливка — 0,2 мс;
- блит картинки в её размере — 0,7 мс, блит с масштабом 85 % — 14 мс,
  растяжение картинки 1×1 — 87 мс;
- собственный цикл смешивания — 1,2 мс.

Вывод: в этой сборке Skia медленны заливки с альфой и масштабированные блиты,
а быстры — непрозрачные заливки, блиты в размере и собственный цикл по
пикселям. Вуаль диалога — это полупрозрачный прямоугольник на всё окно,
поэтому кадр с диалогом и стоил 150 мс.

**Что сделано.**

- native: `fill_translucent_rect` — полупрозрачная заливка прямоугольника без
  углов идёт по пикселям окна с учётом матрицы и клипа; Skia остаётся для
  градиента, тени, свечения, штриха, режима смешивания, поворота и краёв,
  которые не попадают на пиксели.
- native: `blit_image_scaled` — картинка кэша, которая рисуется через масштаб
  (анимация роста попапа), кладётся по пикселям с ближайшим соседом.
- native: картинка кэша рисуется при полной силе, а прозрачность краски
  применяется при возврате — затухание попапа не перерисовывает тень в каждом
  кадре.
- `Window.takePaintDamage`: пока открыт диалог, попап или подсказка, кадр
  красит урон плюс область слоя, а не всё окно.
- `PopupLayer` при шаге анимации портит область содержимого, а не всего окна.

**Что проверено.** Замеры после: вуаль — 16 мс (было 161), наведение на кнопку
в диалоге — 18 мс (было 150), анимированная тень — 16 мс (было 43), анимация
попапа — 17 мс при максимуме 34 мс (было 21 и 56). Гейт дерева: анализатор
чист, форматирование чистое, 1580 обычных тестов и 111 native — зелёные, пять
новых тестов урона в `test/paint_damage_test.dart` — зелёные. Окно с диалогом
над содержимым с тенями и полупрозрачными заливками проверено по снимку.

**Что дальше.** Библиотеки платформ пересобираются в CI: native-джоба
запускается вручную. Заливка через `drawPath` и `drawLine` с альфой осталась
на Skia — больших полупрозрачных фигур через путь в наборе пока нет.

### 2026-12-12 — этап 95: раскладка только видимых строк текста

**Что было.** Пример «Блокнота» использовал обычное поле текста (`TextArea`),
а `TextView` раскладывал документ целиком: на каждый блок — своя раскладка
текста, и все они считались сразу. «Блокнот» держит весь текст в одном блоке,
поэтому поблочная раскладка ничего не давала. Замеры на 50 000 строках
(1,36 МБ, окно 900×640): у `TextArea` открытие 422–621 мс, ввод 339 мс и
масштаб 307 мс, а каретка в конец — 8,6 с, ввод в конце документа — 26 с,
масштаб — 8,9 с; у `TextView` с одним блоком смена масштаба занимала 286 мс,
а с 50 000 блоков — 754 мс. Раскладка 40 видимых строк занимала 0 мс против
646 мс на весь документ.

**Что сделано.** Раскладка стала построчной и виртуальной.

- Новый файл `lib/src/text_lines.dart` держит `TextLineLayouts`: индекс строк
  (`_starts`, `_ends`, `_blocks`), верх и высоту каждой строки, карту
  измеренных раскладок и оценки по образу строки. `update` делает три прохода,
  держит якорь первой видимой строки и отпускает раскладки строк, которые
  окно оставило (`keepLines = 64`). Индекс строк дешёвый и перестраивается,
  когда меняется текст или блоки.
- `TextView` раскладывает только видимые строки. Оценка высоты — среднее
  измеренных строк того же образа; она учится один раз и забывается при смене
  ширины, шрифта, масштаба или направления текста.
- Пустая строка раскладывается с текстом `' '`, а смещения клампируются к
  длине строки — иначе строка без текста имела нулевую высоту и каретку.
- Правило этапа 92 перешло к `TextView`: контрол не растёт на весь документ
  (минимум 80×60), а видимость полосы прокрутки решается по реально
  полученной комнате.
- Прокрутка следует за кареткой, пока человек не прокрутил сам
  (`_followsCaret`), — без этого редактор непригоден.
- У `TextView` появились `fontFamily` и публичные команды буфера обмена
  `copySelection()`, `cutSelection()` и `paste()`.
- Пример «Блокнота» переведён на `TextView` и его API: текст —
  `editor.buffer.text`, каретка — `buffer.moveCaret`, отмена —
  `editor.document.undo()/redo()`, состояние стилей — `isBold`, `isItalic`,
  `isUnderlined`, `isStrikethrough`, слушатель стилей — на `editor.document`.

**Что проверено.** Новый тест `test/text_view_virtual_test.dart` — 9 тестов на
считающей фабрике раскладок: раскладываются только видимые строки, высота
совпадает с полной раскладкой, оценки по образам (заголовок и абзацы),
отпускание раскладок при прокрутке, клик по строке после прокрутки, прокрутка
за кареткой, высота пустой строки, объект вне экрана без рамки, смена шрифта.
Гейт дерева: анализатор чист, форматирование чистое, 1545 обычных тестов и
111 native — зелёные. Смоуки «Блокнота», TextView, TextArea, TextBox, RichText и
ScrollViewer проходят. Замеры на 50 000 строках: открытие 11 мс, ввод 8 мс,
масштаб 3 мс, каретка в конец 0 мс, ввод в конце 9 мс, прокрутка к середине
2 мс; высота 925 006 совпадает с полной раскладкой.

**Что дальше.** `TextView` не обрабатывает `textEditing`, поэтому композиция
IME в нём не работает — пример «Блокнота» эту возможность потерял (п. 63
§7.1). Дальше — вкладки редактора с закрытием страницы (п. 61 §7.1).

### 2026-12-12 — этап 94: стили текста в обычном поле

**Что было.** Обычное поле текста умело только текст: у него не было образа
текста, и программа не могла сделать часть текста жирной, курсивной,
подчёркнутой или зачёркнутой. Стили стояли только у контрола документа, а
native-часть и не знала про зачёркнутый.

**Что сделано.** Поле текста держит документ, а документ — образ кусков текста.

- `TextEditor` держит `Document` и отдаёт его программе (`editor.document`).
  Команды `toggleBold`, `toggleItalic`, `toggleUnderline` и
  `toggleStrikethrough` меняют образ выбранного текста, а `isBoldActive`,
  `isItalicActive`, `isUnderlineActive` и `isStrikethroughActive` говорят, что
  стоит на выбранном тексте. Стиль встаёт и на каретку: он ждёт текста, который
  придёт после неё.
- Стили — это теги документа (`strong`, `emphasis`, `underline`, `strike`),
  поэтому они не мешают друг другу: жирный текст может быть ещё и курсивным.
  Образ кусков текста лежит в стеке отмены вместе с текстом, и Ctrl+Z берёт
  назад и стиль, и текст.
- Клавиши Ctrl+B, Ctrl+I, Ctrl+U и Ctrl+Shift+X меняют стиль выбранного
  текста — те же клавиши, что у контрола документа.
- Поле говорит программе об изменении образа текста
  (`TextEditor.stylesProperty`), так панель кнопок показывает состояние.
- Раскладка текста получила общий помощник: `layoutSpansOf` (`text_spans.dart`)
  режет текст по границам диапазонов и собирает из них span'ы. Её используют и
  контрол документа, и обычное поле.
- `TextSpan` и `RichText` тоже знают про зачёркнутый: набор стилей у всех
  одинаковый.
- native-часть научилась рисовать линию через текст: у span'а текста есть новый
  флаг `DUI_TEXT_SPAN_STRIKETHROUGH`, а C ABI вырос до 20, поэтому библиотеки
  платформ собираются заново.

**Что проверено.** Тест `test/text_styles_test.dart` — поле держит документ,
выбранный текст становится жирным, стили не мешают друг другу, второй вызов
снимает стиль, стиль идёт за текстом, изменение стиля берётся назад и
возвращается, каретка берёт стиль на будущий текст, клавиши меняют стиль, поле
говорит об изменении стиля, а текст файла не меняется. Тест
`test/native_rich_text_test.dart` — native-часть рисует линию через текст, а
поле текста рисует жирную часть текста. Гейт дерева: анализатор чист,
форматирование чистое, 1545 обычных тестов и 111 native — зелёные. Смоуки
примеров «Блокнот», TextArea, TextBox, RichText и TextView проходят.

**Что дальше.** Дальше — скорость: раскладка строится на весь документ, и
большой файл открывается секундами. Нужен native, который считает раскладку
только видимой части текста.


### 2026-12-12 — этап 93: вкладки в примере «Блокнота»

**Что было.** В примере «Блокнота» был один документ на всё окно: следующий
файл открывался поверх прежнего, а меню и полоса состояния показывали только
его. Современный «Блокнот» держит несколько документов сразу, и у каждого
своя вкладка.

**Что сделано.** Каждый документ живёт в своей вкладке.

- Полоса вкладок — это ряд кнопок. Вкладка показывает имя документа, у
  документа, который изменился, в имени стоит звёздочка, а у вкладки впереди
  своя заливка, так что видно, какой документ программа показывает. Кнопка
  «×» закрывает документ, кнопка «+» открывает новый.
- Документ держит своё поле текста, поэтому у каждого документа своя каретка,
  свой выбор и своя история изменений. Программа переносит поле активного
  документа в окно и убирает поля остальных.
- Окно спрашивает пользователя о каждом изменённом документе, а не только о
  том, что впереди, и закрывается, когда вопросы кончились. Смоук отвечает на
  вопросы по очереди, поэтому проверяет, что их было столько же, сколько
  изменённых документов.
- В меню есть «Close tab» и «Next document», а горячие клавиши Ctrl+W и
  Ctrl+Tab переключают документы.

**Что проверено.** Смоук примера (`dart run example/native_notepad.dart
--smoke`) проходит: вкладки открываются и переключаются, у изменённого
документа в имени звёздочка, колесо прокручивает текст, файл записывается и
читается обратно, а окно спрашивает о двух изменённых документах и закрывается
после ответа. Гейт дерева: анализатор чист, форматирование чистое, 1535
обычных тестов и 109 native — зелёные. C ABI не менялся, библиотеки
пересобирать не нужно.

**Что дальше.** Дальше — форматирование текста: жирный, курсив,
подчёркивание и зачёркнутый в буфере редактора и панель стилей в примере.


### 2026-12-12 — этап 92: прокрутка текста в панели и колесо

**Что было.** Текст в примере «Блокнота» не прокручивался. Панель меряет детей
без высоты по своей оси, а поле с текстом, которое прокручивает текст само,
отвечало на это высотой всего документа: панель давала ему 6608 пикселей вместо
окна, и прокручивать было нечего. Колесо в поле текста и в просмотре текста шло
в другую сторону, чем колесо в полосе прокрутки и в таблице: SDL даёт
отрицательную дельту, когда колесо идёт вниз, а текст уезжал вверх.

**Что сделано.** Прокручиваемый контрол больше не растёт на весь документ.

- `TextArea` просит у панели столько места, сколько у него есть, а если места
  нет — минимальное. Высота текста остаётся в extent'е прокрутки, а полоса
  прокрутки приходит из того места, которое поле получило на самом деле: поле
  пересматривает полосу при раскладке.
- `ScrollViewer` ведёт себя так же: он берёт комнату, которая у него есть, и
  минимальную комнату, когда её нет. У зрителя есть минимальный размер
  60×60, чтобы панель не сжала его в ноль.
- Колесо в `TextArea` и `TextView` идёт в ту же сторону, что и в
  `ScrollViewer` и `DataGrid`: отрицательная дельта — колесо вниз — двигает
  текст вниз.

**Что проверено.** Тест `test/text_area_test.dart` — поле в панели
прокручивает текст и не растёт выше панели; колесо вверх в начале текста
ничего не двигает. Тест `test/scroll_viewer_test.dart` — зритель в панели
прокручивает содержимое и не растёт выше панели. Гейт дерева: анализатор
чист, форматирование чистое, 1535 обычных тестов и 109 native — зелёные.
Смоуки примеров «Блокнот», TextArea и ScrollViewer проходят. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Дальше — вкладки и форматирование в примере «Блокнота»:
несколько документов в одном окне и панель стилей текста.


### 2026-12-12 — этап 91: пример «Блокнота»

**Что было.** Примеров, из которых вырастает целая программа, не было: набор
умел многое, но собрать из него редактор было не на чем. Трёх вещей не хватало
самому редактору: программа не могла отказать в закрытии окна, у полосы
состояния не было части в конце, а у полей текста не было семейства шрифта.

**Что сделано.** Собран пример `example/native_notepad.dart` — редактор текста
в духе «Блокнота» Windows: меню, поле текста и полоса состояния.

- Пример держит меню (File, Edit, Format, View, Help), поле текста и полосу
  состояния. Команды меню — это `CallbackCommand`, а хоткеи их живут в
  `Application.hotkeys`, поэтому работают во всём окне.
- Документ живёт в памяти программы, а программа пишет его на диск по команде
  «Save». Кодировка файла сохраняется: UTF-8, UTF-8 с меткой, UTF-16 LE и
  UTF-16 BE читаются и пишутся как были.
- Несохранённые изменения отмечены звёздочкой в заголовке окна, а программа
  спрашивает пользователя, прежде чем их выбросить.
- Зум меняет размер шрифта, полоса состояния показывает место каретки и зум,
  текст написан моноширинным шрифтом, как в «Блокноте».

Набор вырос на три вещи:

- `Window.onCloseRequested` — программа может не дать окну закрыться. Метод
  `close()` возвращает `bool`: окно, которому программа отказала, остаётся
  открытым, а хост native не разрушает сессию такого окна.
- `StatusBar.trailing` — часть в конце полосы: зум, счётчик. Часть измеряется
  вместе с полосой, ставится у правого края и рисуется, а сообщение полосы не
  заезжает на неё.
- `fontFamily` у `TextBox` и `TextArea` — семейство шрифта текста; в таблице
  стилей это свойство `font-family` типа `text-box`. Система берёт свой шрифт,
  если шрифта такой семьи у неё нет.

**Что проверено.** Тест `test/window_close_test.dart` — программа может
оставить окно открытым, окно закрывается, когда программа его отпускает, и
программа спрашивается перед закрытием. Тест `test/status_bar_test.dart` —
часть в конце полосы стоит у правого края, полоса измеряет её, сообщение
полосы не заезжает на неё, часть принадлежит полосе и не может быть взята
другой полосой. Тест `test/text_area_test.dart` — семейство шрифта доходит до
разметки, а новое семейство делает новую разметку. Тест `test/css_test.dart` —
правило `font-family` доходит до поля. Смоук примера (`dart run
example/native_notepad.dart --smoke`) проходит. Гейт дерева: анализатор чист,
форматирование чистое, 1532 обычных теста и 109 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Слои 1–5 и редактор документа (§7.1) закрыты, а пример
показывает, что набор собирает целую программу. Дальше — публикация 0.4.0 на
pub.dev, а это за пользователем: пример «Блокнота» идёт вместе с пакетом.


### 2026-12-12 — этап 90: масштаб анимации popup'а

**Что было.** Popup только появлялся и исчезал: анимация меняла прозрачность
(этап 83). Масштаба не было, хотя трансформация рисунка уже была сделана в
этапе 88.

**Что сделано.** Popup теперь растёт, пока приходит, и уменьшается, пока
уходит. Масштаб сделан через `RenderTransform` — свойство `renderTransform`
элемента.

- Новое свойство слоя — `animationScale`: размер, который popup имеет в
  начале анимации. Размер 1 означает, что popup не меняет размер вовсе.
  Нынешний размер popup доступен как `scale`.
- Размер popup меняется через `renderTransform` содержимого: трансформация
  меняет рисунок элемента и его потомков, но не место в раскладке. Изменение
  рисунка, которое дал программе, остаётся, а масштаб анимации умножается в
  него.
- Popup растёт от места, где он встречается с тем, что его открыло: кончик
  стрелки, а если стрелки нет — середина края хозяина. Стрелка растёт и
  уменьшается вместе с popup.
- Указатель идёт за popup, который растёт: попадание ищется в координатах
  содержимого, а место, которое popup занимает на экране, отличается от его
  места в раскладке. Клик по видимой части popup доходит до содержимого, а
  клик по пустому месту раскладки закрывает popup. Клик сравнивают с popup'ом
  по тому, кто его взял: место клика приходит в координатах того, кто кликнул,
  а содержимое popup нарисовано через изменение рисунка.
- Тема Blueprint задаёт масштаб: `popup-layer { animation-scale: 0.85; }`.
  Новый тип свойства CSS — `animation-scale` у типа `popup-layer`.

**Что проверено.** Тест `test/popup_test.dart` — 6 новых тестов: popup растёт
от размера анимации до полного, рисунок popup в середине анимации меньше,
стрелка растёт вместе с popup, указатель идёт за растущим popup, popup, который
возвращается, пока уходит, не сжимается дважды, popup без масштаба стоит в
полном размере. Тест `test/blueprint_theme_test.dart` — тема задаёт масштаб
0.85. Тест `test/picker_test.dart` — поверхность popup'а стоит в полном
размере (тест ждёт конца анимации). Гейт дерева: анализатор чист,
форматирование чистое, 1519 обычных тестов и 109 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Слой 3 закрыт, и масштаб анимации popup'а, который был
следствием этапа 88, сделан. Дальше по плану — §7.1: следующий слой.


### 2026-12-12 — этап 89: сборка native-библиотеки на macOS

**Что было.** Библиотека `dui_native` не собиралась на macOS с этапа файла
сохранения (78): код диалога файла объявлял панель как панель сохранения, а
свойства выбора файлов и папок есть только у панели открытия. Задача native в
CI идёт с `continue-on-error`, поэтому прогон оставался зелёным, а ошибка
пряталась в его логе.

**Что сделано.** Панель открытия и панель сохранения разведены: общие свойства
остались на типе `NSSavePanel` (панель открытия — его подкласс), а свойства
выбора файлов, папок и нескольких файлов задаются только панели открытия.

**Что проверено.** Гейт дерева: анализатор чист, форматирование чистое, 1512
обычных тестов и 109 native — зелёные. Все три задачи прогона CI `48969659952`
успешны — `Native (windows-latest)`, `Native (ubuntu-24.04)` и `Native (macos-15)`,
и каждая из них сообщает «dui_native ABI 19 loaded from the bundle». Библиотеки
Linux x64 и macOS arm64 взяты из артефактов прогона и положены в staging
`build/dist/`, библиотека Windows x64 пересобрана на этой машине. Чекер релиза
(`python tools/release_check.py`) — все условия выполнены.

**Что дальше.** Слой 3 закрыт, библиотеки всех платформ собраны под C ABI 19.
Дальше по плану — §7.1: следующий слой. Трансформация рисунка открывает
настоящий масштаб анимации popup'а, как у Blueprint.


### 2026-12-12 — этап 88: трансформация рисунка

**Что было.** Элемент нельзя было ни масштабировать, ни повернуть, ни
сдвинуть: рисунок элемента и его потомков всегда был таким, каким его дала
раскладка. Пункт 35 слоя 3 требовал трансформации в native-рисовании, а не
только в раскладке.

**Что сделано.** Появилась трансформация рисунка — `Transform`
(`lib/src/transform.dart`) и свойство `renderTransform` у элемента.

- `Transform` — сдвиг, масштаб и поворот: `offsetX`, `offsetY`, `scaleX`,
  `scaleY` и `rotation` (в радианах). Матрица (`Matrix`) говорит, куда уходит
  точка, и берёт её назад. В геометрии появился `Point.zero`.
- Свойство `renderTransform` меняет рисунок элемента и его потомков, но не
  место в раскладке — как трансформация визуала в WPF. Масштаб и поворот идут
  вокруг середины элемента, а `renderTransformOrigin` меняет эту точку.
- `DrawingContext` получил `pushTransform` и `popTransform`: контекст держит
  изменение рисунка, и изменения стоят друг на друге. Записывающий контекст
  применяет матрицу к записанным фигурам, поэтому тест видит то, что на
  самом деле на экране.
- Native-часть научилась трансформации: C ABI вырос до 19, у окна появились
  `dui_window_push_transform` и `dui_window_pop_transform`, которые кладут
  матрицу на холст Skia. Библиотека Windows x64 пересобрана на этой машине,
  Linux x64 и macOS arm64 собираются в прогоне CI `48965533036`.
- Указатель берёт трансформацию назад: попадание в элемент ищется в его
  координатах, и место в событии указателя — тоже. Поэтому кнопка под
  масштабом остаётся кнопкой, а поле внутри повёрнутого контейнера знает,
  где его нажали.

**Что проверено.** Тест `test/transform_test.dart` — 12 тестов: сдвиг, масштаб,
поворот, масштаб вокруг заданной точки, обратная матрица, тождественная
трансформация, изменение рисунка в контексте, изменения друг на друге,
рисунок элемента через трансформацию, место в раскладке, попадание указателя
и место указателя в своём пространстве. Тест `test/native_transform_test.dart`
— 2 теста: масштабированный элемент занимает в native-окне вчетверо больше
пикселей, а сдвинутый элемент оставляет своё старое место пустым. Гейт
дерева: анализатор чист, форматирование чистое, 1512 обычных тестов и 109
native — зелёные. C ABI вырос до 19, библиотеки пересобраны.

**Что дальше.** Слой 3 закрыт: пункты 30–35 сделаны. Дальше по плану — §7.1:
следующий слой. Трансформация открывает и настоящий масштаб анимации
popup'а, как у Blueprint: анимация может теперь менять рисунок, а не только
прозрачность.


### 2026-12-12 — этап 87: раскрываемая область

**Что было.** В наборе не было области, которая раскрывается и закрывается:
пункт 34 слоя 3 оставался не сделанным.

**Что сделано.** Появился `Expander` (`lib/src/expander.dart`) — область, которая
открывается и закрывается под заголовком.

- Заголовок с названием стоит сверху, а содержимое области — под ним. Заголовок
  работает как кнопка: щелчок по нему открывает область или закрывает её, и
  стрелка заголовка говорит, что именно происходит. Клавиатура делает то же:
  Enter и Space открывают и закрывают область.
- Область открывается и закрывается с анимацией, так что она растёт и
  сжимается, а не появляется разом. Время анимации задаёт тема
  (`animation-duration`), а программа может и совсем отключить её.
- Программа открывает и закрывает область сама (`expand`, `collapse`,
  `toggle`) и слышит об этом (`addExpandedHandler`, `addCollapsedHandler`).
- Содержимое области обрезается по своей рамке, пока область открывается, —
  иначе содержимое лезло бы поверх заголовка.
- Тема красит область: тип CSS — `expander`, у него есть `title-color`,
  `arrow-color`, `header-height` и `header-font-size`. Тема Blueprint красит
  заголовок и стрелку серым.

**Что проверено.** Тест `test/expander_test.dart` — 8 тестов: закрытая область
показывает только заголовок, название стоит в заголовке, щелчок по заголовку
открывает область, щелчок по содержимому её не закрывает, клавиатура открывает
область, программа открывает и закрывает её, программа слышит об этом,
содержимое области принадлежит только ей. Тест
`test/blueprint_theme_test.dart` — заголовок и стрелка серые, как в теме
Blueprint. Гейт дерева: анализатор чист, форматирование чистое, 1500 обычных
тестов и 107 native — зелёные. C ABI не менялся, библиотеки пересобирать не
нужно.

**Что дальше.** Дальше — слой 3 до конца: `RenderTransform` (п. 35). Он требует
трансформации в native-рисовании, а не только в layout, поэтому C ABI выросёт
до 19 и библиотеки всех платн будут пересобраны. Тогда появится и настоящий
масштаб анимации popup'а, как у Blueprint.


### 2026-12-12 — этап 86: сплиттер с произвольными панелями

**Что было.** Граница между двумя частями сплит-view уже тянулась
(`SplitHandle`), но отдельного контрола с произвольными панелями не было:
у слоя 3 пункт 33 оставался наполовину сделанным.

**Что сделано.** Появился `Splitter` (`lib/src/splitter.dart`) — контейнер,
который делит свою комнату между любым числом панелей.

- Панели стоят в ряд или в столбец (`orientation`), а между каждой парой
  стоит граница, которую можно тянуть: панель перед границей растёт, панель
  за ней сжимается. Граница смотрит на размер панелей и на указатель:
  `SplitHandle` получил направление линии (`orientation`) — вертикальная
  линия делит панели, стоящие рядом, горизонтальная — стоящие друг над
  другом, и форма указателя следует за линией.
- Панели делят комнату пропорционально, поэтому окно, меняющее размер,
  сохраняет их соотношение. Размер панели задаёт программа
  (`setPaneSize`), а панель не сжимается меньше `minPaneSize` — под
  указателем панель не исчезает.
- Программа слышит о панели, что сменила размер
  (`addPaneResizedHandler`).
- `Panel` получил хук `onChildrenChanged`: панель, у которой кроме детей
  есть свои части — границы сплиттера, — узнаёт об изменении списка детей
  и держит свои части в согласии с ним.
- Случай `SplitHandle.onDragged` теперь получает всю фазу перетаскивания,
  а не только сдвиг: сплиттеру нужно знать, где перетаскивание началось,
  чтобы считать сдвиг от него.

**Что проверено.** Тест `test/splitter_test.dart` — 10 тестов: панели стоят
рядом и делят комнату, вертикальный сплиттер ставит панели друг над
другом, граница едет за указателем, размер панели задаёт программа, панели
сохраняют пропорции при смене комнаты, панель не сжимается меньше
`minPaneSize`, добавленная панель получает свою границу, программа слышит
о смене размера, указатель над границей меняет форму, несуществующая
панель — ошибка. Гейт дерева: анализатор чист, форматирование чистое,
1491 обычный тест и 107 native — зелёные. C ABI не менялся, библиотеки
пересобирать не нужно.

**Что дальше.** Дальше — слой 3: `Expander` (п. 34) и `RenderTransform`
(п. 35). Последний требует трансформации в native-рисовании, и тогда
появится и настоящий масштаб анимации popup'а, как у Blueprint.


### 2026-12-12 — этап 85: календарь — месяцы, год и клавиатура

**Что было.** Календарь поля даты умел только дни месяца. Ни месяц сменить,
ни год выбрать, ни дату с клавиатуры было нельзя: стрелки в голове не
работали, а название месяца и год были просто текстом.

**Что сделано.** Календарь стал полным: дни, месяцы и годы.

- Голова календаря помнит, что в ней есть название месяца и год: клик по
  названию открывает месяцы года, клик по году — годы десятилетия, а стрелки
  по краям меняют месяц, год или десятилетие — смотря, какой вид открыт.
  Части заголовка получили свои раскладки текста (`namedTextLayout`),
  иначе вторая часть выбрасывала первую.
- Выбор месяца открывает дни этого месяца, выбор года — месяцы этого года.
  Панель измеряет себя по виду, который показывает, поэтому popup'а поля
  меняет свою высоту вместе с видом, а сетка стоит под головой, а не под
  строкой дней недели.
- Клавиатура работает во всех видах: стрелки двигают выбор по сетке (дни — на
  день и на неделю, месяцы — на месяц и на ряд, годы — на год и на ряд),
  Home и End — к краю (день к краю недели, месяц к первому или последнему
  месяцу года, год к первому или последнему году десятилетия), PageUp и
  PageDown — на страницу (в днях на месяц, в месяцах на год, в годах на
  десятилетие; с Shift — на следующую единицу: год, десятилетие, век), Enter и
  Space — выбирают: день закрывает popup, месяц и год открывают следующий вид.
  Календарь забирает фокус при открытии, как `PopupMenu`, поэтому клавиши
  приходят панели, а Escape по-прежнему ловит слой popup'ов.
- День под курсором клавиатуры подсвечивается, как выбранный, только бледнее,
  и то же в видах месяцев и годов.

**Что проверено.** Тест `test/picker_test.dart` — 26 тестов, девять новых:
стрелка головы меняет месяц, название месяца открывает месяцы, год открывает
годы десятилетия, месяц открывает дни, клавиатура выбирает дату, PageUp
двигает календарь на месяц, панель календаря высотой по виду, который
показывает, клавиатура ходит по месяцам и открывает дни, клавиатура ходит по
годам и открывает месяцы. Гейт дерева: анализатор чист, форматирование
чистое, 1481 обычный тест и 107 native — зелёные. Смоук `native_pickers`
прошёл. C ABI не менялся, библиотеки пересобирать не нужно.

**Что дальше.** Дальше — слой 3: `Splitter` (наполовину), `Expander` и
`RenderTransform`. Последний требует трансформации в native-рисовании, и тогда
появится и настоящий масштаб анимации popup'а, как у Blueprint.


### 2026-12-12 — этап 84: стрелка popup'а — общая рамка и правильное место

**Что было.** Стрелка popup'а стояла не там, где надо, и выглядела чужой: у
края popup'а, когда владелец popup'а был шире его, и рамкой отдельно от
popup'а, так что она читалась как приставленный сбоку кусок. А список часов в
поле времени рисовался от левого края окна, а не от края содержимого панели,
и уезжал за пределы popup'а.

**Что сделано.** Стрелка стала частью popup'а, как popover в Blueprint.

- Стрелка указывает на владельца popup'а: она стоит посередине той части
  владельца, которую накрывает popup. Владелец часто шире popup'а (поле во
  всю ширину окна), и тогда стрелка стоит посередине popup'а.
- Рамка popup'а идёт дальше, в скосы стрелки: стрелка рисуется поверх
  поверхности popup'а, её заливка закрывает место, где рамка popup'а пересекает
  стрелку, а рамка стрелки — полоса между контуром стрелки и её заливкой.
  Ширина полосы равна ширине рамки popup'а, поэтому рамка popup'а в том месте,
  где стрелка, прерывается и идёт в скосы.
- Список часов в поле времени стоит внутри popup'а: сетка часов начинается от
  края содержимого панели, как и сетка минут. Раньше сетка часов начиналась от
  нуля, то есть от левого края окна, и уезжала за popup.

**Что проверено.** Тест `test/popup_test.dart` — 21 тест, два новых: стрелка
стоит посередине той части владельца, которую накрывает popup, и рамка popup'а
идёт в скосы стрелки — полоса между контуром стрелки и её заливкой равна
ширине рамки popup'а. Тест `test/picker_test.dart` — список часов стоит внутри
popup'а. Гейт дерева: анализатор чист, форматирование чистое, 1472 обычных
теста и 107 native — зелёные. C ABI не менялся, библиотеки пересобирать не
нужно.

**Что дальше.** Дальше — слой 3: `Splitter` (сделан наполовину), `Expander` и
`RenderTransform`. Последний требует трансформации в native-рисовании, и тогда
появится и настоящий масштаб анимации popup'а, как у Blueprint.

### 2026-12-12 — этап 83: анимация popup'а

**Что было.** Popup появлялся и исчезал мгновенно: он возникал из ниоткуда и
так же исчезал, и это выглядит рвано.

**Что сделано.** Popup теперь появляется и исчезает с анимацией, как popover в
Blueprint: содержимое popup'а проявляется и гаснет.

- Прозрачность поддерева: `DrawingContext` (`lib/src/drawing.dart`) получил
  `pushOpacity` и `popOpacity`. Прозрачность контекста умножается на
  прозрачность каждой краски, что рисуется под ней, поэтому гаснет сразу всё
  дерево, а не каждая краска по отдельности. Прозрачности вложенных контекстов
  перемножаются.
- `PopupLayer` (`lib/src/popup.dart`) — свойство `animationDuration`: время,
  за которое popup появляется и исчезает; ноль — popup появляется и исчезает
  сразу. Геттер `animationProgress` показывает, насколько прошла анимация.
- Popup закрывается сразу: `isOpen` становится ложным, слушатели закрытия
  срабатывают сразу, а содержимое popup'а остаётся в слое до конца анимации.
  Пока popup гаснет, он не берёт клики: клик не доходит ни до содержимого
  popup'а, ни до содержимого под ним.
- Popup, который возвращается, пока гаснет, открывается снова: анимация
  продолжается с того места, на котором остановилась.
- Нативный текст: раскладка текста рисуется мимо контекста, поэтому текст
  спрашивает у контекста его прозрачность
  (`NativeTextDrawingContext.currentOpacity`). Иначе текст popup'а остался бы
  ярким, пока гаснет всё остальное.
- Тема: правило `popup-layer` задаёт время анимации — `animation-duration`.
  В теме Blueprint оно равно `150ms`.
- Время в CSS: парсер `parseCssDuration` (`lib/src/css_property.dart`)
  понимает `ms`, `s` и голое число (миллисекунды).

**Что проверено.** Тест `test/popup_test.dart` — 19 тестов, шесть новых:
popup проявляется при открытии, закрывается сразу и уходит в конце анимации,
рисуется под прозрачностью анимации, popup без анимации встаёт сразу, гаснущий
popup не берёт кликов, возвращающийся popup встаёт на своё место. Тест
`test/css_test.dart` — парсер берёт время в `ms`, в `s` и голое число. Тест
`test/blueprint_theme_test.dart` — тема задаёт popup'ам время анимации.
Гейт дерева: анализатор чист, форматирование чистое, 1469 обычных тестов и 107
native — зелёные. C ABI не менялся, библиотеки пересобирать не нужно.

**Что дальше.** Дальше — слой 3: `Splitter` (сделан наполовину), `Expander` и
`RenderTransform`. Последний требует трансформации в native-рисовании, и тогда
появится и настоящий масштаб анимации popup'а, как у Blueprint.

### 2026-12-12 — этап 82: стрелка popup'а

**Что было.** Всплывающее окно стояло рядом с тем, что его открыло, без всякой
стрелки: между полем и popup'ом не было ничего, и popup нельзя было принять за
часть того, к чему он относится.

**Что сделано.** У слоя popup'ов появилась стрелка, как у popover в Blueprint.

- `PopupLayer` (`lib/src/popup.dart`) — свойства стрелки: `arrowSize` (размер
  стрелки, ноль — стрелки нет), `arrowColor` и `arrowBorderColor`. Стрелка —
  треугольник со скосами под сорок пять градусов; она стоит между владельцем и
  popup'ом и показывает на владельца.
- Размер стрелки задаёт место между владельцем и popup'ом, поэтому popup
  отступает от владельца на столько, сколько занимает стрелка.
- Стрелка идёт за тем, что стоит на самом деле: если popup не поместился под
  владельцем и встал над ним, стрелка смотрит вниз.
- `PopupSurface` — интерфейс содержимого popup'а, у которого есть своя
  поверхность. Стрелка берёт цвета этой поверхности, поэтому она выглядит
  частью popup'а, а не куском, приставленным сбоку. Поверхность объявляют
  меню, список в рамке, панели полей выбора и список подсказок.
- Клик по стрелке не закрывает popup: стрелка — часть popup'а.
- Слои окна теперь следуют за темой окна: `Window.overlay`,
  `Window.tooltipLayer` и `Window.dialogLayer` получают тему окна, поэтому
  правило CSS `popup-layer` доходит до слоя popup'ов.
- Тема: правило `popup-layer` задаёт размер стрелки и её цвета.

**Что проверено.** Тест `test/popup_test.dart` — 13 тестов, пять новых:
стрелка показывает на владельца, стрелка идёт за размещением, popup у курсора
остаётся без стрелки, стрелка берёт цвета поверхности, клик по стрелке не
закрывает popup. Гейт дерева: анализатор чист, форматирование чистое, 1461
обычный тест и 107 native — зелёные. C ABI не менялся, библиотеки
пересобирать не нужно.

**Что дальше.** Дальше — анимация popup'а: появление и исчезновение, как у
popover в Blueprint.

### 2026-12-12 — этап 81: подложка popup'ов выбора

**Что было.** Popup-панели полей выбора рисовались без подложки: календарь
даты, список часов и минут и сетка цветов стояли прямо поверх содержимого
окна — только текст и выбранные ячейки, без карточки и без рамки. Поля выбора
имели свой фон, а их popup'ы — нет.

**Что сделано.** Popup выбора получил свою поверхность, и она тематическая.

- `PickerField` (`lib/src/picker_field.dart`) — свойства поверхности popup'а:
  `popupBackground`, `popupBorderColor`, `popupBorderWidth`, `popupTextColor`,
  `popupMutedColor`, `popupChosenColor` и `popupChosenBackground`. Панель
  берёт цвета у поля-владельца, поэтому тема красит popup правилами самого
  поля.
- `drawPickerPopupSurface` — общий рисователь подложки: заливка и рамка.
- Панели (`_CalendarPanel`, `_TimePanel`, `_ColorGrid`) рисуют подложку первой,
  а содержимое — с отступом вокруг (`popupPadding`), чтобы рамка не липла к
  содержимому. Хит-тест панелей переведён на новую геометрию.
- Цвета панелей перестали быть константами: цвет текста, приглушённый цвет и
  цвет с заливкой выбранного значения задаёт тема.
- Тема: у правила `picker-field` обеих тем Blueprint появились свойства
  popup'а. В тёмной теме popup тёмный, а текст в нём светлый.

**Что проверено.** Тест `test/picker_test.dart` — 16 тестов, три новых:
подложка popup'а, тема popup'а, программа красит popup. Пример
`example/native_pickers.dart` показывает три поля и проверяет их в смоук-режиме.
Гейт дерева: анализатор чист, форматирование чистое, 1456 обычных тестов и 107
native — зелёные. C ABI не менялся, библиотеки пересобирать не нужно.

**Что дальше.** Дальше по плану §7.1 — слой 3: `Splitter` (частично),
`Expander` и `RenderTransform`.

### 2026-12-12 — этап 80: поле с подсказками

**Что было.** По плану §7.1 взят `AutoCompleteBox` (п. 44) — слой 4, последний
пункт слоя.

**Что сделано.** Поле, у которого под собой открывается список подсказок.

- `AutoCompleteBox` (`lib/src/auto_complete_box.dart`) — поле с подсказками:
  список подсказок открывается под полем в popup-слое окна, и в нём стоят
  только те подсказки, которые подходят под текст поля.
- Правило подбора задаёт программа: `match` — это функция
  `(suggestion, text) => bool`. По умолчанию подсказка начинается с текста
  поля, а регистр не важен.
- Список показывает первые `visibleRows` подсказок (по умолчанию пять), чтобы
  длинный список не делал popup выше окна.
- Клавиатура: стрелки перебирают выбор по кругу, Enter берёт выбранную
  подсказку и ставит её текстом поля, Escape закрывает список. Фокус остаётся
  в поле, пока список открыт: слой popup забирает фокус себе, а поле
  возвращает его себе, иначе печать прерывалась бы открытием списка.
- Программа слышит про изменение текста (`addSearchHandler`) и про выбор
  подсказки (`addSuggestionChosenHandler`).
- Тема красит список: тип CSS `auto-complete` задаёт цвет текста подсказки,
  цвет и заливку выбранной подсказки, заливку и рамку списка.

**Что проверено.** Тест `test/auto_complete_box_test.dart` (12 тестов) — зелёный.
Пример `example/native_auto_complete.dart` показывает два поля с подсказками и
проверяет их в смоук-режиме. Гейт дерева: анализатор чист, форматирование
чистое, 1453 обычных теста и 107 native — зелёные. C ABI не менялся, библиотеки
пересобирать не нужно.

**Что дальше.** Слой 4 закрыт. Дальше по плану §7.1 — слой 3: `Splitter`
(частично), `Expander` и `RenderTransform`.

### 2026-12-12 — этап 79: поля выбора даты, времени и цвета

**Что было.** По плану §7.1 взяты `DatePicker`, `TimePicker` и `ColorPicker`
(пп. 41, 42) — слой 4.

**Что сделано.** Три поля, у которых одно общее: поле показывает значение и
открывает под собой всплывающее окно, где значение выбирают.

- `PickerField` (`lib/src/picker_field.dart`) — основа: поле показывает
  значение, нажатие открывает popup под полем, Escape его закрывает, а само
  значение принадлежит программе.
- `DatePicker` (`lib/src/date_picker.dart`) — поле даты: под ним открывается
  календарь с днями месяца и стрелками, которые меняют месяц. Дата может быть
  null, а текст даты задаёт программа (`format`).
- `TimePicker` (`lib/src/time_picker.dart`) — поле времени: под ним открывается
  список часов и минут; выбор часа оставляет список открытым, выбор минуты
  закрывает его. Шаг минут задаёт программа (`minuteStep`).
- `ColorPicker` (`lib/src/color_picker.dart`) — поле цвета: под ним открывается
  сетка цветов, палитра которой задаёт программа (`palette`).

Тема красит поля выбора: типы CSS `picker-field`, `date-picker`, `time-picker`
и `color-picker`.

У `Color` появились части цвета (`red`, `green`, `blue`, `alpha`), из которых
складывается текст цвета в поле.

**Что проверено.** Новый тест `test/picker_test.dart` — 13 тестов: поле показывает
дату и время и текст цвета, программа задаёт формат даты, нажатие открывает
popup, выбор дня в календаре ставит дату и закрывает popup, выбор часа меняет
час и оставляет список открытым, выбор минуты закрывает список, выбор цвета
ставит цвет, Escape закрывает popup, тема красит поле. Пример
`example/native_pickers.dart` показывает три поля и проверяет их в смоук-режиме.
Гейт дерева: анализатор чист, форматирование чистое, 1441 обычный тест и 107
native — зелёные. C ABI не менялся.

**Что дальше.** Дальше по плану §7.1 — слой 4: `AutoCompleteBox`, поле с
подсказками в popup-окне. Из слоя 3 остались `Splitter` (частично), `Expander`
и `RenderTransform`.

### 2026-12-12 — этап 78: поле поиска, поле числа и сохранение файла

**Что было.** По плану §7.1 взяты `SearchField`, `NumberField` и
`SaveFileDialog` (пп. 39, 40, 43) — слой 4.

**Что сделано.** Три вещи, которые по смыслу связаны: поле, в котором ищут,
поле, в котором ставят число, и диалог, в котором файл сохраняют.

- `SearchField` (`lib/src/search_field.dart`) — поле поиска: знак `×` в конце
  поля убирает текст, Escape убирает текст тоже, а программа слышит про каждое
  изменение текста (`addSearchHandler`), поэтому ищет, пока человек печатает.
  Знак слышит нажатие раньше текста (событие `previewPointerDown`), поэтому
  нажатие на знак не двигает каретку поля.
- `NumberField` (`lib/src/number_field.dart`) — поле числа: текст поля и есть
  истина числа, знаки в конце поля и стрелки меняют число на шаг, границы
  (`minimum`, `maximum`) держат его в узде, а цифры после точки (`digits`)
  задают вид числа. Пока текст не число, `value` равен null, и программа знает,
  что поле держит то, чем нельзя пользоваться.
- `SaveFileDialog` — диалог сохранения системы: `Window.showSaveFileDialog` и
  `FileDialog.showSave` отдают путь выбранного файла, имя файла по умолчанию
  (`defaultName`) и фильтры уходят в диалог.

Тема красит новые типы CSS: `search-field` (цвет знака) и `number-field` (цвет
знаков).

Native-часть получила `dui_window_save_file_dialog` (C ABI 18): диалог открытия
и диалог сохранения теперь одна функция с флагом, а система говорит разное —
`IFileSaveDialog` и `FOS_OVERWRITEPROMPT` на Windows, `gtk_file_dialog_save` и
`gtk_file_dialog_set_initial_name` на Linux, `NSSavePanel` на macOS.

**Что проверено.** Новый тест `test/search_field_test.dart` — 5 тестов: знак
появляется вместе с текстом и убирает его, Escape убирает текст, программа
слышит про каждое изменение, текст отдаёт знаку место. Новый тест
`test/number_field_test.dart` — 10 тестов: число читается из текста, знаки и
стрелки меняют его, границы держат число в узде, программа ставит число и текст
следует за ним. Тест `test/file_dialog_test.dart` — 3 новые проверки: окно и
`FileDialog` отдают путь сохранённого файла и имя по умолчанию. Пример
`example/native_search_fields.dart` показывает поле поиска, поле числа и кнопку
сохранения и проверяет их в смоук-режиме. Гейт дерева: анализатор чист,
форматирование чистое, 1428 обычных тестов и 107 native — зелёные. C ABI вырос
до 18, библиотеки пересобраны.

**Что дальше.** Дальше по плану §7.1 — слой 4: `DatePicker` / `TimePicker`,
`ColorPicker` и `AutoCompleteBox`. Из слоя 3 остались `Splitter` (частично),
`Expander` и `RenderTransform`.

### 2026-12-12 — этап 77: дочерние окна приложения

**Что было.** По плану §7.1 взяты дочерние окна приложения (п. 52) — пока в
процессе было одно окно.

**Что сделано.** Окно ОС научилось иметь родителя, и сделано это без нового вида
окна: дочернее окно — это то же самое `Window`, у которого есть родитель.

- `Window.parent` — окно, которому принадлежит это окно. Дочернее окно стоит
  над родителем и уходит вместе с ним.
- `Window.isModal` — модальное дочернее окно: пока оно открыто, родитель не
  получает ввод.
- `Window.isOpen` — окно показано и не закрыто.
- `Application.windows` — открытые окна приложения.
- `Application.show(window, {parent})` — показывает окно в приложении и
  назначает ему родителя.

```dart
final child = Window(
  title: 'Settings',
  width: 320,
  height: 200,
  content: content,
);
await application.show(child, parent: window);
```

Native-часть получила функцию `dui_window_create_child` (C ABI 17): система
создаёт окно и говорит ей, что это дочернее окно (`SDL_SetWindowParent`), а
модальность — `SDL_SetWindowModal`. Хост держит сессию каждого окна и создаёт
дочернее окно, если у окна есть открытый родитель.

Цикл приложения переехал на все окна: он живёт, пока открыто хоть одно окно, и
рисует кадры всех открытых окон. Окно, которое закрывают, закрывает и своих
детей, так что программа не оставляет окно ОС без родителя. Отдельно поправлено
показание окна: система держит дочернее окно скрытым, пока родитель не на
экране, поэтому показ повторяется, а не считается сделанным один раз.

**Что проверено.** Новый тест `test/child_window_test.dart` — 6 тестов: окно
помнит родителя, `Application.show` добавляет окно в список открытых, закрытие
родителя закрывает детей. Новый native-тест
`test/native_child_window_test.dart` — 5 тестов: `dui_window_create_child` даёт
дочернему окну свой номер, дочернее окно рисует свои кадры, окно без родителя
не создаётся, хост показывает дочернее окно и уводит его вместе с родителем.
Пример `example/native_child_window.dart` показывает окно с дочерним и модальным
дочерним окном и проверяет их в смоук-режиме. Гейт дерева: анализатор чист,
форматирование чистое, 1410 обычных тестов и 107 native — зелёные. C ABI вырос
до 17, библиотеки пересобраны.

**Что дальше.** Дальше по плану §7.1 — слой 4: `SearchField`, `NumberField` и
`SaveFileDialog`, потом `DatePicker` / `TimePicker`, `ColorPicker` и
`AutoCompleteBox`. Из слоя 3 остались `Splitter` (частично), `Expander` и
`RenderTransform`.

### 2026-12-12 — этап 76: диалог и строка состояния

**Что было.** По плану §7.1 взяты `Dialog` / `MessageBox` и `StatusBar` — слой 5.

**Что сделано.** Окно теперь держит три слоя над содержимым, и это не
украшение, а разное поведение.

- Слой всплывающих окон (`PopupLayer`) закрывает себя, когда клик падает мимо
  всплывающего окна, и забирает фокус себе.
- Слой подсказок (`TooltipLayer`) не перехватывает клики вовсе: подсказка —
  текст для глаза, и содержимое под ней должно остаться живым.
- Слой диалогов (`DialogLayer`) перехватывает клики мимо диалога и не отдаёт их
  содержимому под собой: диалог модален. Содержимое под диалогом гаснет под
  вуалью, фокус уходит в диалог и возвращается тому, кто его держал, когда
  диалог закрывается.

Диалог (`Dialog`) держит заголовок, тело и кнопки ответа. `show()` отдаёт
`Future<DialogResult>`, поэтому программа ждёт ответа так:

```dart
final answer = await window.showDialog(
  MessageBox(title: 'Сохранить файл?', message: 'Файл ещё не сохранён.'),
);
```

`MessageBox` — готовый диалог с вопросом и кнопками ответов: кнопка ответа
закрывает диалог со своим результатом, а Escape закрывает его без ответа
(`DialogResult.close`). Диалог держит фокус внутри себя, поэтому Tab ходит по
его controls, а не по содержимому под ним.

`StatusBar` (`lib/src/status_bar.dart`) — полоса внизу окна: сообщение и значок
в начале. Сообщения стоят в стеке: `showMessage` кладёт сообщение сверху,
`popMessage` убирает верхнее и показывает то, что под ним, а `clearMessages`
чистит стек.

Тему красят новые типы CSS: `dialog` и `status-bar`.

**Что проверено.** Новый тест `test/dialog_test.dart` — 11 проверок: диалог
стоит в середине окна, клик мимо диалога не доходит до содержимого, кнопка
ответа закрывает диалог со своим результатом, Escape закрывает его без ответа,
фокус уходит в диалог и возвращается назад, диалог рисуется поверх затемнённого
содержимого, у `MessageBox` есть кнопки ответов, а строка состояния держит
сообщение и стек сообщений. Пример `example/native_dialog.dart` показывает
диалог и строку состояния и проверяет их в смоук-режиме. Гейт дерева: анализатор
чист, форматирование чистое, 1404 обычных теста и 102 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Дальше по плану §7.1 — дочерние окна приложения: это работа с
native-частью, окно ОС со своим деревом и своими событиями. Потом слой 4
(`SearchField`, `NumberField`, `DatePicker` / `TimePicker`, `ColorPicker`,
`SaveFileDialog`, `AutoCompleteBox`).

### 2026-12-12 — этап 75: подсказки, поверхности и мелкие метки

**Что было.** По плану §7.1 взят слой 5 — оформление и окна: `Tooltip`,
`Card` / `Surface`, `Badge` / `Chip`.

**Что сделано.** Слой 5 идёт по частям: сначала оформление, потом диалоги,
строка состояния и дочерние окна.

Подсказка (`Tooltip`, `lib/src/tooltip.dart`) принадлежит элементу: элемент
забирает её через `attachTo`, и она приходит, когда указатель стоит на элементе
дольше, чем `delay` (полсекунды по умолчанию). Указатель, который ушёл, убирает
подсказку. Карточка подсказки (`TooltipCard`) рисует тёмное тело с тенью и
держит либо текст, либо контрол программы.

Подсказка стоит в своём слое окна (`Window.tooltipLayer`), а не в слое
всплывающих окон. Причина в поведении: слой всплывающих окон перехватывает
клики, что падают мимо всплывающего окна, а подсказка не должна ничего
перехватывать — иначе содержимое под ней перестаёт отвечать. Свой слой рисуется
над содержимым и над всплывающим окном, но в проверку попадания указателя он
не входит.

`Surface` (`lib/src/surface.dart`) — контейнер с круглым телом, заливкой, рамкой
и полями вокруг содержимого. `Card` — та же поверхность, что стоит над
содержимым и отбрасывает тень: тень приходит вместе с карточкой, а тема, у
которой есть своя тень, побеждает.

`Badge` и `Chip` (`lib/src/badge.dart`) — мелкие метки. Значок держит счёт и не
меньше `minSize` в обе стороны, поэтому значок с одной цифрой круглый. Метка
может быть съёмной: знак на её конце забирает её, и программа слышит об этом в
`onClose`.

Всё новое оформление красит тема: в `css_property.dart` появились типы
`surface`, `card`, `badge`, `chip` и `tooltip-card`, а в теме Blueprint — правила
для них.

**Что проверено.** Три новых теста: `test/tooltip_test.dart` — 8 проверок,
`test/surface_test.dart` — 6 проверок, `test/badge_test.dart` — 7 проверок.
Пример `example/native_decorations.dart` показывает подсказку, карточку, значок
и метку и проверяет их в смоук-режиме. Гейт дерева: анализатор чист,
форматирование чистое, 1393 обычных теста и 102 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Дальше по плану §7.1 — слой 5 до конца: `Dialog` /
`MessageBox`, `StatusBar` и дочерние окна приложения. Потом слой 4
(`SearchField`, `NumberField`, `DatePicker` / `TimePicker`, `ColorPicker`,
`SaveFileDialog`, `AutoCompleteBox`).

### 2026-12-12 — этап 74: формат Word

**Что было.** По проекту §9 сделан формат Word: импорт и экспорт `docx`.

**Что сделано.** Формат Word сделан вместе с тем, что под ним лежит.
Файл документа Word — это пакет: ZIP-архив, внутри которого части документа.
`ZipReader` читает архив, `ZipWriter` пишет его, а части пакета — XML,
который читает `parseXml` и пишет `XmlWriter`. Сжатие архива нужно
`dart:io` — сжатие архивов есть в системной библиотеке, поэтому новая
зависимость не понадобилась.

`DocxCodec` читает абзацы, заголовки (по стилю `Heading1`…`Heading6` и по
любому стилю, в имени которого есть `heading`), списки (по `w:numPr`, а
порядок списка — по формату нумерации из `word/numbering.xml`), цитаты (по
стилю с именем `quote`), куски кода, переносы строк, табуляции, ссылки (по
отношениям документа) и картинки (по `w:drawing` и `a:blip`). Вид текста
читается из `w:rPr`: жирный, курсив, подчёркивание, зачёркивание и цвет.
Пишет кодек то же самое: `w:p` с `w:pPr`, `w:r` с `w:rPr`, `w:hyperlink` с
отношением, `w:drawing` с картинкой в `word/media`. Пакет собирается целиком:
`[Content_Types].xml`, `_rels/.rels`, `word/_rels/document.xml.rels`,
`word/styles.xml`, `word/numbering.xml` и `word/document.xml`.

Байты картинки объекта лежат в атрибуте `data` объекта строкой в алфавите
base64, поэтому картинка переживает путь туда и обратно. Объект без байтов
в файл Word не пишется: в файле для картинки нет места.

Заодно в builder появился `writeStyled` — запись текста с собственным видом
без именованного тега, — так как документ Word держит вид прямо в run, а не
в теге.

**Что проверено.** Новый тест `test/docx_codec_test.dart` — 10 проверок:
документ читается обратно, байты документа — байты пакета, чужие байты не
читаются, заголовок держит уровень, список держит порядок, цитата держит
свой вид, жирный и курсив держат вид, цвет держит вид, ссылка держит
цель, картинка держит имя, размер и байты. Гейт дерева: анализатор чист,
форматирование чистое, 1372 обычных теста и 102 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Слой 6 редактора документа закрыт: этапы 68–74 сделаны.
Дальше по плану §7.1 — слой 5 и слой 4 (`Tooltip`, `Card`, `Dialog`,
`SearchField`, `NumberField`, `DatePicker`, `ColorPicker`, `SaveFileDialog`,
`AutoCompleteBox`) и слой 2 (`DataGrid`).

### 2026-12-12 — этап 73: подсветка синтаксиса

**Что было.** По проекту §9 сделана подсветка синтаксиса: `SyntaxHighlighter`,
`SyntaxRegistry` и производный слой, который не попадает в файл.

**Что сделано.** Подсветка — производный слой: `SyntaxHighlighter` даёт вид
частей текста по имени языка, `SyntaxRegistry` держит подсветчики по именам
языков, а контрол спрашивает реестр о подсветчике языка блока кода и кладёт
его под разметку документа. Ни сам документ, ни файл документа, ни стек
отмены про подсветку не знают — она считается и выбрасывается.

Вместе с подсветкой починились span'ы раскладки. Раньше контрол клал в
раскладку по span'у на каждый диапазон документа, и такие span'ы могли
лежать друг на друге — а раскладка native идёт по ним по порядку и текст
дублировался. Теперь контрол сначала решает вид каждого куска текста, а
span'ами становятся только куски со своим видом, и span'ы никогда не лежат
друг на друге. Порядок видов такой же, как в документе: подсветка синтаксиса
— основа, вид тега ложится на неё, прямой вид диапазона — на тег. Значит,
разметка человека лежит поверх подсветки, и подсветка не прячет то, что
написал человек.

**Что проверено.** Новый тест `test/syntax_test.dart` — 7 проверок: реестр
находит подсветчик по имени языка, подсветчик того же языка заменяет старый,
подсветчик уходит по имени языка; в контроле слово языка берёт цвет
подсветчика, текст без подсветчика сохраняет свой вид, подсветка не доходит
до документа, а разметка документа лежит поверх подсветки. Пример
`example/native_text_view.dart` получил блок кода с языком и свой
подсветчик. Гейт дерева: анализатор чист, форматирование чистое, 1362
обычных теста и 102 native — зелёные. C ABI не менялся, библиотеки
пересобирать не нужно.

**Что дальше.** Следующий этап — формат Word: импорт и экспорт `docx`
(этап 74 §9). Запись журнала о пересборке библиотек под ABI 16 лежит в
записи про этап 72.

### 2026-12-12 — этап 72: объекты и медиа

**Что было.** По проекту §9 сделаны объекты и медиа: объект внутри текста,
виджет программы на его месте и знак объекта в native-раскладке.

**Что сделано.** Объект в модели документа получил путь от текста до экрана.
`Document.insertEmbedAt` кладёт в текст знак объекта (U+FFFC) и записывает
сам объект, `removeEmbedAt` убирает и знак, и объект, а `embedAt` и
`embedById` находят объект по месту и по имени. Знак и объект — две ступени
отмены: знак идёт первым, объект вторым, и отмена возвращает их в том же
порядке, в каком они были сделаны.

Раскладка текста узнала про объекты. `TextLayoutOptions` несёт места
объектов (`TextLayoutPlaceholder` — начало, конец, ширина и высота), а
`TextLayout` отдаёт прямоугольники объектов (`placeholderRects`). Бэкенд без
окна считает ширину букв по-разному: буква места объекта занимает ширину
коробки объекта, а строка с объектом растёт до его высоты. Геометрия текста
без объектов не изменилась ни на копейку — старые формулы остались отдельной
веткой.

Native-часть выросла до C ABI 16: в заголовке появилась структура
`DuiTextPlaceholder`, у опций раскладки — поля мест объектов, а в функциях
— `dui_text_layout_placeholder_rects`, что отдаёт прямоугольники объектов.
Абзац Skia собирается с placeholder'ами: `addPlaceholder` ставит коробку
объекта на место знака, и знак не рисуется. Цвет и размер коробки считаются
в физических пикселях, а наружу отдаются в логических.

Контрол `TextView` показывает объекты и даёт программе решать, как они
выглядят. `embedPainter` рисует объект в его прямоугольнике, `embedBuilder`
даёт объекту виджет программы: виджет делается, когда объект появляется в
документе, и живёт, пока объект в документе, и он забирает указатель, так
что программа слышит клик по своему объекту раньше контрола. `insertEmbed`
кладёт объект в текст под каретку, `removeEmbed` убирает его вместе со
знаком, `selectedEmbed` говорит, какой объект выбран, а `embedRect` отдаёт
его прямоугольник на экране. Размер коробки берётся из атрибутов `width` и
`height`, а если их нет — из `defaultEmbedWidth` и `defaultEmbedHeight`.

**Что проверено.** Новый тест `test/document_embed_test.dart` — 14 проверок:
знак объекта встаёт в текст и держит смещения, объект находится по месту и по
имени, объект уходит вместе со знаком, отмена возвращает объект и знак, а
redo — снова; имя объекта не повторяется. В контроле: объект занимает коробку
своего размера, размер берётся из атрибутов, программа даёт объекту виджет,
виджет стоит на месте объекта, painter рисует объект, виджет уходит вместе с
объектом, контрол кладёт объект в документ, а контрол, который нельзя менять,
не меняет ничего. Тест `test/native_text_layout_test.dart` вырос до 3
проверок: объект в native-тексте занимает коробку своего размера, а текст без
объектов не имеет коробок. Пример `example/native_text_view.dart` получил
объект в документ, кнопку «Object» и проверки в смоуке. Гейт дерева:
анализатор чист, форматирование чистое, 1355 обычных тестов и 102 native —
зелёные. C ABI вырос до 16, библиотека Windows пересобрана на этой машине.

**Что дальше.** Следующий этап — подсветка синтаксиса: `SyntaxHighlighter`,
`SyntaxRegistry` и производный слой, который не попадает в файл (этап 73
§9). Абзац журнала о том, что библиотеки Linux и macOS под ABI 16 будут
пересобраны через CI, лежит в следующей записи.

### 2026-12-12 — этап 71: команды правки

**Что было.** По проекту §9 сделаны команды правки: жирный, курсив, заголовок,
цитата, списки и снятие разметки.

**Что сделано.** Команды разметки живут в `Document`: `toggleTag` добавляет
тег к выбранному тексту или снимает его, `isTagActive` говорит, держит ли тег
выбранный текст, `setHeadingLevel`, `toggleQuote` и `toggleList` меняют вид
блока, `removeMarkup` снимает разметку с выбранного текста. Теги набора
приходят со своим видом: `strong` — жирный, `emphasis` — курсив, `underline` —
подчёркивание, `strike` — зачёркивание, `code` — моноширинный. Каретка без
выделения берёт тег на ожидание: тег ждёт в каретке пустым диапазоном, и
буквы, что приходят туда, берут его с собой — так же, как отложенная метка в
редакторе кода.

Команды письма живут в контроле `TextView`: `toggleBold`, `toggleItalic`,
`toggleUnderline`, `toggleStrikethrough`, `toggleCode`, `setHeadingLevel`,
`toggleQuote`, `toggleBulletList`, `toggleOrderedList` и `removeMarkup`, — и
состояние команд `isBold`, `isItalic`, `isUnderlined`, `isStrikethrough`,
`isCode`, `isQuote`, `isBulletList`, `isOrderedList` и `headingLevel` для
панели программы. Клавиши: Ctrl+B — жирный, Ctrl+I — курсив, Ctrl+U —
подчёркивание, Ctrl+E — моноширинный, Ctrl+Shift+X — зачёркивание, Ctrl+Alt+1…6 —
заголовок, Ctrl+Shift+7 — нумерованный список, Ctrl+Shift+8 — список с точками.
Пример `example/native_text_view.dart` получил панель кнопок с этими командами.

**Что проверено.** Новый тест `test/document_commands_test.dart` — 11 проверок:
тумблер тега добавляет и снимает тег, тег набора приходит со своим видом,
каретка берёт тег на ожидание и буквы, что приходят туда, берут его с собой,
повтор команды снимает ожидание, заголовок меняет вид блока и его уровень,
цитата включается и выключается, список с точками и список со счётом
включаются и выключаются, команда берёт все блоки выделения, разметка
снимается с выбранного текста, отмена возвращает и команду разметки, и команду
блока. Тест `test/text_view_test.dart` вырос до 16 проверок: клавиши делают
текст жирным и курсивным, блок — заголовком и пунктом списка, команды контрола
меняют разметку, а контрол, который нельзя менять, не меняет ничего. Смоук
примера проверяет команду разметки и команду блока. Гейт дерева: анализатор
чист, форматирование чистое, 1340 обычных тестов и 100 native — зелёные. C ABI
не менялся, библиотеки пересобирать не нужно.

**Что дальше.** Следующий этап — объекты и медиа: эмбеды, виджеты программы и
знак объекта в раскладке (этап 72 §9). Там C ABI вырастет до 16, и библиотеки
платформ придётся пересобрать.

### 2026-12-12 — этап 70: контрол документа

**Что было.** По проекту §9 сделан контрол, который показывает документ и
позволяет его писать.

**Что сделано.** Появился `TextView` (`lib/src/text_view.dart`): он держит
`Document` и показывает его блоки один под другим. Каждый блок — абзац
раскладки текста, а диапазоны документа, что попали в блок, становятся
span'ами абзаца; атрибуты блока дают размер шрифта (заголовок больше
абзаца), семейство шрифта (кусок кода — моноширинный), отступ (цитата и
пункт списка) и поле после блока. Каретка и выбор — каретка и выбор буфера
документа: указатель ставит каретку и тянет выбор, клавиши двигают каретку,
удаляют, печатают, отменяют и возвращают правку, а Enter делит блок на два.
Полоса прокрутки появляется, когда документ не влезает, и колесо мыши
прокручивает документ. `readOnly` не даёт изменить документ.

В `Document` добавлены `splitBlock` — деление блока на два по месту — и
свободные `attributes` документа: части файла, которые набор не знает.

**Что проверено.** Новый тест `test/text_view_test.dart` — 10 проверок: блоки
стоят друг под другом, заголовок больше абзаца, клик ставит каретку, протяжка
выбирает текст, печать идёт в документ, Enter делит блок, отмена возвращает
правку, Ctrl+A выбирает всё, read-only не даёт печатать, полоса прокрутки
появляется, когда документ не влезает. Пример `example/native_text_view.dart`
показывает документ с заголовком, абзацем, цитатой и пунктом списка; его
смоук проверяет, что блоки и разметка на месте, что печать доходит до
документа и что отмена возвращает правку, и рисует 3 кадра. Гейт дерева:
анализатор чист, форматирование чистое, 1323 обычных теста и 100 native —
зелёные. C ABI не менялся, библиотеки пересобирать не нужно.
**Что дальше.** Следующий этап — команды правки: жирный, курсив, подчёркивание,
заголовок, цитата, списки и отмена разметки (этап 71 §9).

### 2026-12-12 — этап 69: файл документа и импорт с экспортом

**Что было.** По проекту §9 сделан формат файла и сборка документа, а с ними
первые чужие форматы.

**Что сделано.** Появился `DocumentCodec` (`lib/src/document_codec.dart`) — база
для чужих форматов: `DocumentImporter` (`format`, `canRead`, `read`) и
`DocumentExporter` (`format`, `write`), а форма, что читает и пишет, делает
оба. `DocumentFormat` (`lib/src/document_format.dart`) — каноничный JSON
документа: `format`, `version`, `text`, `tags`, `ranges`, `blocks`, `embeds`,
`marks`, `attributes`; неизвестный тип блока, неизвестный атрибут и неизвестное
свойство вида переживают путь через набор без потерь. `DocumentBuilder`
(`lib/src/document_builder.dart`) — способ писать документ: текст, блоки, теги
и объекты держатся в шаге, и импортёр не считает смещения руками. Готовы
`MarkdownCodec` (`lib/src/markdown_codec.dart`) и `HtmlCodec`
(`lib/src/html_codec.dart`): читают и пишут заголовки, абзацы, списки, цитаты,
куски кода, разделители, а также жирный, курсив, код и ссылки.

**Что проверено.** Новый тест `test/document_format_test.dart` — 15 проверок:
файл держит текст и блоки; документ проходит через файл и возвращается тем
же (текст, блоки, теги, вид, цвет, якоря, объекты); неизвестные части файла
выживают; читатель отличает свой формат от чужого; сборщик пишет блоки, теги
и объекты; читатель Markdown читает блоки и знаки текста, писатель пишет
блоки назад, а текст проходит через читателя и писателя без правок; то же
самое для HTML. Гейт дерева: анализатор чист, форматирование чистое, 1313
обычных тестов и 100 native — зелёные. C ABI не менялся, библиотеки
пересобирать не нужно.

**Что дальше.** Следующий этап — контрол `TextView`: блоки документа, вид их
частей, каретка, выбор и прокрутка (этап 70 §9).

### 2026-12-12 — этап 68: модель документа с разметкой

**Что было.** По проекту §9 и `doc/editor.md` сделан первый шаг: модель
документа — текст и таблицы диапазонов поверх него.

**Что сделано.** Появились файлы модели: `lib/src/document.dart` (`Document`),
`lib/src/text_style.dart` (`TextStyle`), `lib/src/text_tag.dart` (`TextTag`,
`TextTagTable`), `lib/src/text_mark.dart` (`TextMark`, `TextMarkTable`),
`lib/src/text_iter.dart` (`TextIter`), `lib/src/document_block.dart`
(`DocumentBlock`, `BlockTypes`), `lib/src/text_embed.dart` (`TextEmbed`),
`lib/src/text_style_range.dart` (`TextStyleRange`). `Document` держит текст
(`TextBuffer`), таблицу имён, таблицу якорей, блоки, диапазоны разметки и
объекты; он читает вид текста, теги, блок, объект и якоря по месту и меняет
разметку через `applyTag`, `removeTag`, `applyStyle`, `removeStyle`,
`insertBlock`, `removeBlock`, `setBlockType`, `insertEmbed`, `removeEmbed`.
Диапазоны едут вместе с текстом по правилам §9: текст, написанный в начале
диапазона, входит в него, а написанный в конце — нет; блок растёт с обеих
сторон, а объект не берёт текста. Отмена разметки лежит в том же стеке, что
и отмена текста, поэтому порядок отмены общий.

`TextBuffer` (`lib/src/text_buffer.dart`) научился говорить о правке: новая
`TextBufferChange` (место правки, ушедший текст, пришедший текст и вид
изменения — сделано, взято назад, возвращено) и слушатель
`addChangeListener`; стек отмены буфера стал доступен для своих записей —
`pushUndo`. Это единственная правка существующего класса.

**Что проверено.** Новый тест `test/document_test.dart` — 21 проверка:
диапазон едет с текстом, текст в конце диапазона остаётся вне его, текст в
начале входит в него, диапазон держит текст, что пришёл на место ушедшего,
отмена возвращает диапазон вместе с текстом, отмена и повтор разметки,
порядок вида (сначала тег, потом свой вид), блок растёт с конца, объект уезжает
от текста, якоря двигаются и держат гравитацию, `TextIter` знает знак и текст
и переступает пару суррогата, `TextStyle` держит неизвестные свойства, таблица
имён говорит о смене, буфер говорит о месте правки. Гейт дерева: анализатор
чист, форматирование чистое, 1298 обычных тестов и 100 native — зелёные. C ABI
не менялся, библиотеки пересобирать не нужно.

**Что дальше.** Следующий этап — формат файла и сборка: `DocumentFormat`
(каноничный JSON), `DocumentBuilder`, `DocumentImporter` и `DocumentExporter`,
а с ними импорт и экспорт Markdown и HTML (этап 69 §9).

### 2026-12-12 — этап 67: проект редактора документа

**Что было.** Задача: доработать набор до редактора документа с разметкой и
форматированием — подход GTK (`TextView`, `TextBuffer`, `TextTag`, `TextIter`,
`TextMark`) и возможности уровня Zed, CodeMirror и TipTap (подсветка
синтаксиса, разные блоки, вставка виджетов и медиаданных), плюс простой,
понятный и расширяемый формат загрузки и выгрузки, чтобы импорт и экспорт
из md, html и docx писались легко. Порядок работ: сначала проработать API,
после — реализовать.

**Что сделано.** Спроектирован API редактора. Полный проект — новая
страница `doc/editor.md`: модель (плоский текст и таблицы диапазонов, в
духе Zed и CodeMirror, а не дерево узлов TipTap), состав модели
(`Document`, `TextStyle`, `TextTag` и `TextTagTable`, `TextMark` и
`TextMarkTable`, `TextIter`, `DocumentBlock`, `TextEmbed`, `TextStyleRange`),
правила сдвига диапазонов при правке текста и при отмене, формат файла
(JSON: `format`, `version`, `text`, `tags`, `ranges`, `blocks`, `embeds`,
`marks`, `attributes`), API импорта и экспорта (`DocumentImporter`,
`DocumentExporter`, `DocumentCodec`, `DocumentFormat`, `DocumentBuilder`),
контрол `TextView` и слой подсветки синтаксиса (`SyntaxHighlighter`,
`SyntaxRegistry`). Решения, риски и план этапов записаны в §9 и в §7.1
(слой 6, пункты 53–60).

**Что проверено.** Изменений в коде нет — этап проектирования. Проверено,
что проект ложится на существующий набор: `TextBuffer` даёт текст, выбор и
стек отмены, native-раскладка уже умеет span'ы (C ABI 15), а диапазон
документа ложится на span напрямую. Понадобится одна правка `TextBuffer`:
слушатель изменения текста с местом правки и видом изменения.

**Что дальше.** Этап 68 — модель: `Document` и вся таблица типов, сдвиг
диапазонов вместе с текстом и отмена разметки. Затем этап 69 — формат
файла и импорт с экспортом md и html, этап 70 — `TextView`.

### 2026-12-12 — этап 66: библиотеки пересобраны под ABI 15

**Что было.** ABI вырос до 15 (этап 65), а библиотеки в staging-каталоге
`build/dist/` были собраны раньше: Linux x64 и macOS arm64 лежали там от
прогона CI для релиза 0.3.0, а Windows x64 была собрана до коммита, что
поднял ABI. Пакет с такими библиотеками Dart-часть не грузит: она
сверяет номер ABI и отказывается открывать старую библиотеку.

**Что сделано.** Native-job CI пересобрал библиотеки Linux x64 и macOS
arm64 из исходников (прогон `48864579779`, все три задачи зелёные), а
Windows x64 пересобрана на этой машине из уже закоммиченного исходника.
Все три библиотеки лежат в `build/dist/<платформа>-<архитектура>/`, а
комплект релиза 0.4.0 собран заново: `python tools/package.py --dist
--version 0.4.0` ставит библиотеку Windows через install-правила CMake,
кладёт её в staging и собирает папку `../duix-publish` с библиотеками
трёх платформ. Страница `doc/deployment.md` называет новый ABI.

**Что проверено.** `python tools/release_check.py` — «Every condition of
the release is met»: версия пакета 0.4.0, обе части говорят ABI 15,
библиотеки всех трёх платформ лежат в staging и новее коммита, что
поднял ABI. `dart pub publish --dry-run --directory ../duix-publish` —
«Package has 0 warnings». `dart run tool/verify_published.dart
../duix-publish/native/bin/windows-x64/dui_native.dll` — библиотека из
комплекта грузится и рисует текст. Проверка комплекта самого пакета тоже
зелёная: «dui_native ABI 15 loaded from the bundle».

**Что дальше.** Публикация 0.4.0 на pub.dev остаётся за владельцем:
`dart pub publish --directory ../duix-publish` просит учётную запись
pub.dev, поэтому её делают руками с машины владельца. Дальше слой 4
продолжается: `SearchField` (п. 39 §7.1), `NumberField` (п. 40), а потом
`DatePicker` и `TimePicker` (п. 41).

### 2026-12-12 — этап 65: текст, у которого части имеют свой вид

**Что было.** В наборе не было текста с частями разного вида: `Label`
показывает одну строку одним видом, а `Hyperlink` — отдельный контрол на
ссылку. Текст с жирным словом посреди, с цветом и со ссылкой приходилось
собирать из контейнеров и отдельных меток, и такой текст не знал, где в
нём ссылка.

**Что сделано.** Появился класс `TextSpan` (`lib/src/text_span.dart`) —
часть текста со своим видом: текст части, её `bold`, `italic`,
`underline`, `color` и `href`. Span под другим span'ом берёт вид того, кто
его держит, поэтому span говорит только о том, что меняет, а «ничем»
значит «как у того, кто выше». Появился контрол `RichText`
(`lib/src/rich_text.dart`) — текст, который держит дерево span'ов: `span`
задаёт дерево, `parts` отдаёт его листья с их видом, а `text` — сам
текст. Span с `href` — ссылка: клик по ней зовёт `onLinkActivated` с
целью ссылки, а указатель стоит над ссылкой рукой.

Главное — native-слой: SkParagraph умеет span'ы, а раскладка текста
принимала строку. В структуру опций раскладки добавлен список span'ов
(`DuiTextSpan` со смещениями в UTF-16, цветом и флагами), native собирает
абзац по кускам со своим стилем, а новая функция
`dui_text_layout_span_at` ищет span под точкой. Обрезка текста (многоточие)
теперь помнит части: span, который порезали, стоит на месте своего куска,
а его номер в списке остаётся прежним, поэтому ссылка под указателем
находится и в обрезанном тексте. C ABI вырос с 14 до 15.

**Что проверено.** `test/rich_text_test.dart` — двенадцать тестов: текст
контрола равен тексту дерева, вид наследуется от того, кто держит span,
span может выключить вид того, кто выше, части рисуются своими цветами,
клик по ссылке зовёт `onLinkActivated`, указатель над ссылкой стоит рукой,
а обрезанный текст не теряет ссылку. `test/native_rich_text_test.dart` —
пять native-тестов: часть текста со своим цветом доходит до экрана
(красные пиксели есть, и они правее чёрных), жирный кусок шире обычного
того же текста, курсивный кусок наклонён (его пиксели отличаются от
пикселей прямого куска), подчёркнутый кусок достаёт ниже прямого, а
`dui_text_layout_span_at` находит span под точкой и не находит span
отрезанной части текста. Пример `example/native_rich_text.dart` показывает
текст со ссылкой в окне, а его смоук-режим находит ссылку под указателем и
открывает её. Гейт дерева: анализатор чист, форматирование чистое, 1277
обычных тестов и 100 native — зелёные.

**Что дальше.** Следующий этап — пересборка библиотек под ABI 15: Windows
собирается на этой машине, Linux и macOS — в CI (как этап 56). Дальше слой 4
продолжается: `SearchField` (п. 39 §7.1), `NumberField` (п. 40), а потом
`DatePicker` и `TimePicker` (п. 41).

### 2026-12-12 — этап 64: поле, что прячет свой текст

**Что было.** В наборе не было поля, что прячет свой текст: `TextBox` и
`TextArea` показывают то, что в них напечатали, и пароль в них виден.

**Что сделано.** В `TextEditor` появился крючок `maskCharacter`: поле без
маски показывает свой текст как есть, а поле с маской показывает эту маску
вместо каждого знака текста, — так прячет текст поле пароля в GTK. Маска
стоит там, где стоят знаки, поэтому каретка и выбор остаются на своих
местах. Появился контрол `PasswordBox` (`lib/src/password_box.dart`) — поле
`TextBox` с маской `•` по умолчанию; свойство `mask` меняет знак маски, а
нулевая маска показывает текст как есть. Текст поля остаётся в контроле, но
в дерево семантики он не попадает: экранный диктор пароль не читает.

**Что проверено.** `test/password_box_test.dart` — поле рисует маску вместо
текста, текст остаётся в контроле, маску можно сменить и отключить, маска
стоит там же, где знаки (каретка и выбор совпадают с обычным полем), дерево
семантики не выдаёт текст, выбор и копирование работают как в обычном поле.
Пример `example/native_password_box.dart` показывает поле в окне, а его
смоук-режим набирает текст и проверяет, что в дереве семантики его нет.
Гейт дерева: анализатор чист, форматирование чистое, 1264 обычных тестов и
94 native — зелёные. C ABI не менялся, библиотеки пересобирать не нужно.

**Что дальше.** Следующий этап — `RichText` с `TextSpan` (п. 36 §7.1): жирный,
курсив, цвет и ссылки. Тут нужна правка native-слоя: SkParagraph умеет
spans, а текущий API раскладки принимает строку, поэтому C ABI вырастет до 15
и библиотеки всех платформ придётся пересобрать.

### 2026-12-12 — этап 63: метка, у которой текст можно выбрать и скопировать

**Что было.** В наборе не было метки, у которой текст можно выбрать и
скопировать: `Label` стоит в дереве и больше ничего не умеет, а выбирать
текст умели только поля ввода, которые правят его.

**Что сделано.** Появился `SelectableLabel`
(`lib/src/selectable_label.dart`) — по образцу выбираемой метки GTK. Указатель
выбирает часть текста, выбор стоит под текстом, а метка берёт фокус, поэтому
клавиатура её достаёт: `Ctrl+A` выбирает весь текст, `Ctrl+C` кладёт выбранное
в буфер обмена, и `Ctrl+Insert` копирует так же. Выбор — это `TextSelection` в
смещениях кодовых единиц UTF-16, как выбор в поле ввода, `selectedText` отдаёт
сам выбранный текст, а `onSelectionChanged` слышит о смене выбора. Смена текста
подрезает выбор, чтобы он не вышел за текст. Тема Aqua красит текст метки так
же, как текст обычной метки.

**Что проверено.** `test/selectable_label_test.dart` — клик берёт фокус и ставит
каретку, протяжка выбирает часть текста (и назад тоже), клик без протяжки
снимает выбор, `Ctrl+C` копирует выбранное в буфер, `Ctrl+A` выбирает весь
текст, слушатель слышит о смене выбора, выбранный текст рисуется под текстом,
метка занимает столько же места, сколько обычная, выбор не выходит за текст,
вторая кнопка мыши ничего не меняет. Пример
`example/native_selectable_label.dart` показывает метку в окне, а его смоук-режим
выбирает текст указателем и жмёт `Ctrl+A`. Гейт дерева: анализатор чист,
форматирование чистое, 1257 обычных тестов и 94 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Следующий этап — `PasswordBox`, поле с маскированным вводом
(п. 38 §7.1).

### 2026-12-12 — этап 62: холст режет детей, что вышли за его край

**Что было.** `Canvas` рисовал детей без обрезки, и ребёнок, поставленный за
пределы холста, залезал на виджеты под ним: в примере `native_canvas.dart`
плашка «Move me», опущенная семь раз кнопкой «Move down», уезжала за доску и
накрывала ряд кнопок. В GTK контейнер всегда режет детей своей границей:
обрезка контейнера содержит обрезки всех его детей, а ребёнок получает
пересечение со своей.

**Что сделано.** `Canvas` рисует детей под обрезкой своих границ, как любой
контейнер GTK. Пример поправлен: плашка не выходит за доску, движение
ограничено её краем.

**Что проверено.** `test/canvas_test.dart` — ребёнок, стоящий наполовину за
краем холста, рисуется под обрезкой холста (без правки тест падает). Новый
`test/native_canvas_test.dart` читает пиксели окна: без обрезки за холстом
остаётся 24 000 пикселей ребёнка, с обрезкой — ноль, а внутри холста пиксели
есть. Смоук примера проверяет, что плашка не выходит за доску после девяти
нажатий. Гейт дерева: анализатор чист, форматирование чистое, 1245 обычных
тестов и 94 native — зелёные. C ABI не менялся, библиотеки пересобирать не
нужно.

**Что дальше.** Слой 3 сделан наполовину: остались `Splitter` (п. 33, сделан
наполовину), `Expander` (п. 34) и `RenderTransform` (п. 35). Следующий этап
выбирает пользователь: слой 4 (`RichText`, `SelectableLabel`, `PasswordBox`) —
§7.1.

### 2026-12-12 — этап 61: сетка равных ячеек

**Что было.** В наборе не было контейнера с равными ячейками: `Grid` задаёт
размеры ячеек треками, и программа должна была сама их посчитать, а ряд
картинок одного размера приходилось раскладывать вручную.

**Что сделано.** Появился `UniformGrid` (`lib/src/uniform_grid.dart`) — по
образцу `UniformGrid` of WPF. Сетка делит свою комнату на равные ячейки:
`columns` и `rows` говорят, сколько ячеек, а нулевой счёт значит, что сетка
считает его по детям — одни колонки дают строки, одни строки дают колонки, а
без обоих каждый ребёнок стоит в своей строке. `spacing` держит ячейки друг
от друга, а дети заполняют свою ячейку: их собственное выравнивание решает,
где они стоят в ней. Ячейка без предела по размеру берёт размер самого
большого ребёнка.

**Что проверено.** `test/uniform_grid_test.dart` — дети стоят в равных
ячейках, строки и колонки считаются по детям, промежуток между ячейками,
ячейка без предела по размеру, скрытые дети не считаются, выравнивание ребёнка
внутри ячейки, смена числа колонок и проверка счётчиков. Пример
`example/native_uniform_grid.dart` показывает сетку в окне, а его смоук-режим
проверяет равные ячейки и смену числа колонок. Гейт дерева: анализатор чист,
форматирование чистое, 1244 обычных тестов и 93 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Слой 3 сделан наполовину: остались `Splitter` (п. 33, сделан
наполовину), `Expander` (п. 34) и `RenderTransform` (п. 35). Следующий этап
выбирает пользователь: слой 4 (`RichText`, `SelectableLabel`, `PasswordBox`) —
§7.1.

### 2026-12-12 — этап 60: холст с абсолютным позиционированием

**Что было.** В наборе не было контейнера, который ставит детей по координатам:
`Box` и `StackPanel` кладут детей в ряд или в столбец, `Grid` меряет их по
трекам, а `DockPanel` прижимает ребёнка к краю. Поставить элемент в точку
было нечем.

**Что сделано.** Появился `Canvas` (`lib/src/canvas.dart`) — по образцу
`GtkFixed` of GTK. Ребёнок стоит в точке, которую задаёт программа:
`Canvas.put` задаёт точку целиком, `Canvas.setLeft` и `Canvas.setTop` — её
стороны, а `Canvas.setWidth` и `Canvas.setHeight` дают ребёнку размер.
Ребёнок без размера оставляет тот, о котором просит сам. Холст не раскладывает
детей: он только меряет общий их прямоугольник и ставит каждого ребёнка на
место. Точка — это место поля ребёнка, поэтому поле отодвигает его от заданной
точки, а выравнивание ребёнка решает, где он стоит внутри своего места.

**Что проверено.** `test/canvas_test.dart` — дети стоят в своих точках, холст
меряет прямоугольник детей, заданные ширина и высота дают ребёнку размер,
выравнивание ребёнка решает, где он стоит внутри своего места, свойства
читаются обратно, скрытый ребёнок не входит в прямоугольник, ошибочные
координаты и размеры отвергаются. Пример `example/native_canvas.dart`
показывает холст в окне, а его смоук-режим проверяет точки и перемещение.
Гейт дерева: анализатор чист, форматирование чистое, 1234 обычных тестов и 93
native — зелёные. C ABI не менялся, библиотеки пересобирать не нужно.

**Что дальше.** Следующий этап — `UniformGrid`, сетка равных ячеек
(п. 32 §7.1).

### 2026-12-12 — этап 59: панель с переносом строк

**Что было.** В наборе не было контейнера, который переносит детей по
строкам: `Box` ставит их в один ряд, а `Grid` задаёт размеры ячеек сам.
Собрать ряд из «плашек», который переносится на новую строку, было нечем.

**Что сделано.** Появился `WrapPanel` (`lib/src/wrap_panel.dart`) — по образцу
`AdwWrapBox` of libadwaita. Дети стоят в ряд, и новая строка начинается там,
где следующий ребёнок уже не влезает в строку. `orientation` выбирает строки
или столбцы, `spacing` — промежуток между детьми в строке, `lineSpacing` —
между строками. Строка занимает размер самого высокого ребёнка, а положение
ребёнка в строке задаёт его собственное выравнивание, как в GTK. Дети, что
просят о свободном месте вдоль оси панели (`expandsHorizontally` или
`expandsVertically`), делят остаток строки, как в `Box`. Ребёнок шире панели
занимает строку целиком и сжимается до ширины панели.

**Что проверено.** `test/wrap_panel_test.dart` — перенос на новую строку,
высота строки по самому высокому ребёнку и положение ребёнка внутри строки,
промежутки между детьми и между строками, вертикальная панель с переносом в
столбцы, делёж остатка строки, направление справа налево, ребёнок шире
панели, панель без предела по ширине, скрытые дети и проверка промежутков.
Пример `example/native_wrap_panel.dart` показывает панель в окне, а его
смоук-режим проверяет перенос. Гейт дерева: анализатор чист, форматирование
чистое, 1226 обычных тестов и 93 native — зелёные. C ABI не менялся,
библиотеки пересобирать не нужно.

**Что дальше.** Следующий этап — `Canvas`, контейнер абсолютного
позиционирования (п. 31 §7.1).

### 2026-12-12 — этап 58: растяжение разделено по осям, как в GTK

**Что было.** Растяжение было одним флагом `isExpanding` на обе оси: панель
делила свободное место между всеми детьми, которые просят о нём, и ребёнок не
мог попросить о ширине, не попросив о высоте. В GTK растяжение — это два
свойства, `hexpand` и `vexpand`, и ребёнок просит о свободном месте только
вдоль своей оси.

**Что сделано.** У элемента появились `expandsHorizontally` и
`expandsVertically` — `hexpand` и `vexpand` GTK. `isExpanding` остался
сокращением: он просит о свободном месте вдоль обеих осей и работает как
раньше, поэтому прежний код не сломался. `Box` и `StackPanel` дают свободное
место тем детям, которые просят о нём вдоль оси самой панели: горизонтальная
панель смотрит на `expandsHorizontally`, вертикальная — на
`expandsVertically`. Выравнивание осталось прежним: `horizontalAlignment` и
`verticalAlignment` по умолчанию `stretch`, то есть `FILL` GTK, — виджет
занимает то место, которое дал ему родитель. Контейнеры вне панелей не
менялись: `Grid` задаёт размеры треками, `DockPanel` отдаёт остаток
последнему ребёнку, `Overlay` размещает детей сам, а `ScrollViewer`
растягивает содержимое до вьюпорта.

**Что проверено.** `test/box_test.dart` — ребёнок горизонтальной панели
просит о ширине и получает свободное место, а ребёнок, который просит о
высоте, не получает ничего; `isExpanding` просит обе оси сразу.
`test/layout_constraints_test.dart` — вертикальная панель отдаёт свободное
место тому ребёнку, который просит о нём. Гейт дерева: анализатор чист,
форматирование чистое, 1215 обычных тестов и 93 native — зелёные. C ABI не
менялся, библиотеки пересобирать не нужно.

**Что дальше.** Следующий этап выбирает пользователь: слой 3 (`WrapPanel`,
`Canvas`, `UniformGrid`) или слой 4 (`RichText`, `SelectableLabel`,
`PasswordBox`) — §7.1.

### 2026-12-12 — этап 57: кольцо фокуса не выходит за таблицу

**Что было.** Кольцо фокуса выбранной строки рисовалось вне тела таблицы. Базовый класс рисует кольцо в `renderCore`, а тело таблицы обрезает строки в `renderContentCore`, поэтому кольцо уходило над полосой заголовков и за границу таблицы: при прокрутке на 40 px кольцо стояло на 4736 пикселях вне таблицы.

**Что сделано.** Таблица рисует кольцо фокуса сама, внутри обрезки тела, поэтому кольцо режется телом, как строки, — так же, как это делает таблица GTK. Для этого в `TemplatedControl` появился крючок `drawsOwnFocusRing`: контрол, который рисует кольцо сам, отвечает `true`, и базовый класс кольцо не рисует.

**Что проверено.** `test/native_data_grid_test.dart` — нативный тест читает пиксели окна: кольцо выбранной строки есть в таблице, а после прокрутки за её пределы вне таблицы не остаётся ни одного пикселя кольца (без правки тест падает с 4736 пикселями). `test/data_grid_test.dart` — шестьдесят пять тестов, среди них «кольцо фокуса обрезается телом таблицы»: кольцо рисуется, пока тело таблицы обрезано. Гейт дерева: анализатор чист, форматирование чистое, 1211 обычных тестов и 93 native — зелёные.

**Что дальше.** Следующий этап выбирает пользователь: слой 3 (`WrapPanel`, `Canvas`, `UniformGrid`) или слой 4 (`RichText`, `SelectableLabel`, `PasswordBox`) — §7.1.

### 2026-12-12 — этап 56: библиотеки пересобраны под ABI 14

**Что было.** ABI вырос до 14 (этап 54), а библиотеки в staging-каталоге `build/dist/` были собраны раньше: Linux x64 и macOS arm64 лежали там от прогона CI для релиза 0.3.0, а Windows x64 была собрана за минуту до коммита, что поднял ABI. Пакет с такими библиотеками Dart-часть не грузит: она сверяет номер ABI и отказывается открывать старую библиотеку.

**Что сделано.** Native-job CI пересобрал библиотеки Linux x64 и macOS arm64 из исходников (прогон `48838204624`, все три задачи зелёные), а Windows x64 пересобрана на этой машине из уже закоммиченного исходника. Все три библиотеки лежат в `build/dist/<платформа>-<архитектура>/`, а комплект релиза 0.4.0 собран заново: `python tools/package.py --dist --version 0.4.0` ставит библиотеку Windows через install-правила CMake, кладёт её в staging и собирает папку `../duix-publish` с библиотеками трёх платформ.

**Что проверено.** `python tools/release_check.py` — все условия релиза выполнены: версия 0.4.0 в `pubspec.yaml` и в заголовке `CHANGELOG.md`, native-часть и Dart-часть говорят ABI 14, `tool/verify_published.dart` ждёт ABI из `NativeBindings.expectedAbiVersion`, а библиотеки всех трёх платформ в staging новее коммита `d0811fa`, что поднял ABI. Сквозная проверка бандла проходит: «dui_native ABI 14 loaded from the bundle, shaped width 93.4», и библиотека из самой дистрибуции грузится и шейпит текст. `dart pub publish --dry-run --directory ../duix-publish` заканчивается без единого предупреждения, архив весит 28 МБ.

**Что дальше.** Публикация 0.4.0 на pub.dev — за пользователем: `dart pub publish --directory ../duix-publish`.

### 2026-12-12 — этап 55: множественный выбор мышью в таблице

**Что было.** Таблица выбирала мышью только одну строку: клик с `Ctrl` или `Shift` был неотличим от обычного, потому что события указателя не несли состояние клавиш. Это было в техдолге (п. 39 §4) и требовало правки native-слоя.

**Что сделано.** Теперь состояние клавиш приходит с событием указателя (этап 54), и таблица читает его: обычный клик выбирает одну строку и отнимает выбор у остальных, `Ctrl` с кликом добавляет строку к выбору или отнимает её, а `Shift` с кликом расширяет выбор от последней выбранной строки — так же, как это делает таблица GTK.

**Как это устроено.** Выбор держит модель выделения на несколько строк, а якорь выбора помнит, от какой строки выбор растёт: `Ctrl` зовёт `toggle` модели, `Shift` — `extendTo`, а обычный клик чистит выбор и выбирает строку, поэтому якорь встаёт на неё.

**Что проверено.** `test/data_grid_test.dart` — шестьдесят четыре теста: `Ctrl` с кликом добавляет строку к выбору, второй такой же клик отнимает её, `Shift` с кликом расширяет выбор от последней выбранной строки. Пример `example/native_data_grid.dart` проверяет в smoke-режиме, что `Ctrl` с кликом выбирает много строк. Гейт дерева: анализатор чист, форматирование чистое, 1210 обычных тестов и 92 native — зелёные.

**Что дальше.** ABI вырос до 14, поэтому библиотеки Linux x64 и macOS arm64 пересобираются в native-job CI, а комплект релиза 0.4.0 собирается заново (этап 56).

### 2026-12-12 — этап 54: события указателя несут состояние клавиш

**Что было.** События указателя не несли состояние клавиш `Shift`, `Ctrl`, `Alt` и `Meta`, поэтому клик с ними было нельзя отличить от обычного. Поле состояния клавиш в структуре события было и раньше, но для мыши его просто не заполняли: native-слой брал состояние только у событий клавиатуры.

**Что сделано.** Native-слой кладёт в событие указателя состояние клавиш, которое читает `SDL_GetModState()`, и Dart-часть передаёт его в `PointerEventArgs`: у события указателя теперь есть `shiftPressed`, `controlPressed`, `metaPressed` и `altPressed`, а также `primaryShortcutPressed`. Окно передаёт состояние дальше — и `dispatchPointerDown`, `dispatchPointerUp` и `dispatchPointerMove` принимают его, поэтому тест может послать клик с `Ctrl`.

**Что изменилось в ABI.** ABI вырос с 13 до 14: библиотека должна нести состояние клавиш в событиях указателя. Структура события при этом не изменилась — поле состояния клавиш было и раньше, — но номер ABI всё равно вырос: библиотека старше этого номера не умеет отдавать состояние клавиш мыши, а Dart-часть отказывается грузить такую библиотеку. Значит, библиотеки всех платформ нужно пересобрать (этап 56).

**Что проверено.** `test/events_test.dart` — событие указателя несёт состояние клавиш. `tool/verify_native.dart` грузит свежесобранную библиотеку и читает `dui_native ABI 14`. Гейт дерева: анализатор чист, форматирование чистое, 1206 обычных тестов и 92 native — зелёные.

### 2026-12-12 — этап 53: ширина колонки по разделителю

**Что было.** Ширину колонки таблицы задавала программа один раз, и пользователь не мог её изменить: в GTK4 и в Blueprint границу между колонками можно тянуть мышью.

**Что сделано.** Между колонками таблицы стоят разделители — тонкая линия с широкой полосой вокруг, чтобы её можно было поймать мышью. Указатель над разделителем берёт форму изменения ширины, а перетаскивание отдаёт колонке рядом новую ширину. Программа задаёт ширину сама через `setColumnWidth` и читает её через `columnWidth`, а `canResizeColumns` говорит таблице, нужны ли разделители.

**Как это устроено.** Разделители — дети таблицы, поэтому берут её тему и рисуются вместе с полосой заголовков. Таблица помнит ширину каждой колонки, а колонка отдаёт только начальную ширину, поэтому ширина, что задал пользователь, не теряется. Разделители встают на место при каждой раскладке и при каждом листании вбок, иначе они бы отстали от колонок.

**Что проверено.** `test/data_grid_test.dart` — шестьдесят тестов: перетаскивание разделителя меняет ширину колонки, программа задаёт ширину сама и не может сделать её меньше `minimumColumnWidth`, у таблицы без разделителей ширина не меняется, а указатель над разделителем берёт форму изменения ширины. Пример `example/native_data_grid.dart` проверяет в smoke-режиме, что разделитель меняет ширину колонки. Гейт дерева: анализатор чист, форматирование чистое, 1205 обычных тестов и 92 native — зелёные.

### 2026-12-12 — этап 52: выбор многих строк и полосы таблицы

**Что было.** Модель выделения таблицы держала одну строку, поэтому `Shift` со стрелками ничем не расширял выбор, а выбрать все строки было нечем. Клик по строке и не оставлял других выбранных строк, если программа давала таблицы модель выделения на несколько строк. И строки таблицы не могли чередоваться полосами, как строки таблицы Blueprint.

**Что сделано.** Модель выделения таблицы по умолчанию держит много строк: `Shift` со стрелками расширяет выбор, `Ctrl+A` выбирает все строки, а обычный клик выбирает одну строку и отнимает выбор у остальных. У таблицы появился цвет чередующихся строк `alternatingRowColor` — цвет фона нечётных строк; по умолчанию он пуст, и тема красит его через тип `data-grid` в таблице стилей.

**Что осталось.** Множественный выбор мышью — `Ctrl` и `Shift` с мышью — по-прежнему не работает: события указателя не несут состояние клавиш, а native-слой не отдаёт его. Это требует правки C ABI и пересборки библиотек, поэтому вопрос остаётся в техдолге (п. 39 §4).

**Что проверено.** `test/data_grid_test.dart` — пятьдесят шесть тестов: `Shift` со стрелками расширяет выбор, `Ctrl+A` выбирает все строки, клик выбирает одну строку и отнимает выбор у остальных, нечётные строки берут цвет полос, а по умолчанию полос нет. Пример `example/native_data_grid.dart` показывает полосы и проверяет в smoke-режиме, что `Ctrl+A` выбирает все строки. Гейт дерева: анализатор чист, форматирование чистое, 1201 обычный тест и 92 native — зелёные.

### 2026-12-12 — этап 51: контекстный клик по строке таблицы

**Что было.** У таблицы не было контекстного меню: правый клик по строке ничего не делал. В GTK4 у таблицы есть меню строки, и правый клик по строке выбирает её и открывает меню в точке указателя.

**Что сделано.** У `DataGrid` появился построитель контекстного меню: программа задаёт функцию, что берёт таблицу, строку и номер строки и возвращает меню. Правый клик по строке выбирает строку и открывает меню в точке указателя — так же, как это делает дерево GTK. Таблица без построителя правый клик просто игнорирует. Меню открывается в popup-слое окна, поэтому оно переживает перерисовку таблицы и закрывается по клику мимо или по Escape.

**Как это устроено.** Таблица держит `PopupMenu` и закрывает прежнее меню перед новым, а меню показывается через popup-слой окна таблицы. Построитель вызывается только когда под указателем есть строка, так что меню пустой строки не бывает.

**Что проверено.** `test/data_grid_test.dart` — пятьдесят один тест: правый клик открывает меню строки и выбирает строку под указателем; таблица без построителя правый клик игнорирует; меню держит предметы построителя; меню закрывается по требованию. Пример `example/native_data_grid.dart` показывает меню строки и проверяет в smoke-режиме, что правый клик открывает его. Гейт дерева: анализатор чист, форматирование чистое, 1196 обычных тестов и 92 native — зелёные.

### 2026-12-12 — этап 50: свои виджеты в ячейках таблицы

**Что было.** Таблица рисовала строки сама, поэтому в ячейке мог стоять только текст значения колонки: кнопка, иконка или любой другой виджет в ячейке был невозможен. Это было в техдолге (п. 39 §4).

**Что сделано.** Колонка таблицы может задать построитель ячейки — функцию, что берёт строку и возвращает элемент, который стоит в ячейке. Таблица строит элемент только для строк, что стоят в видимой части таблицы, и отпускает его, когда строка уходит, — так колонка с виджетом не стоит виджета на каждую строку. Виджет ячейки берёт строку ячейки своими данными, а значение колонки остаётся нужным для сортировки.

**Как это устроено.** Виджеты ячеек — дети таблицы, поэтому берут её тему и данные. Таблица собирает их при раскладке и рисует вместе со строками, обрезая их по месту таблицы, а при новом порядке строк и при новых строках модели виджеты строятся заново.

**Что проверено.** `test/data_grid_test.dart` — сорок семь тестов: ячейка показывает свой виджет, а текст значения колонки не рисуется; таблица строит виджеты только для видимых строк; виджет ячейки берёт данные своей строки; виджеты освобождаются, когда строка уходит; виджеты строятся заново, когда таблицу сортируют. Пример `example/native_data_grid.dart` показывает виджет в ячейке и проверяет в smoke-режиме, что таблица его построила. Гейт дерева: анализатор чист, форматирование чистое, 1192 обычных теста и 92 native — зелёные.

### 2026-12-12 — этап 49: горизонтальная прокрутка таблицы

**Что было.** Таблица листалась только вниз: колонка, что шире места таблицы, обрезалась по краю, и увидеть её правую часть было нельзя. Прокрутка вбок была в техдолге (п. 39 §4).

**Что сделано.** У `DataGrid` своя горизонтальная прокрутка: колонки стоят одна за другой, как в `GtkColumnView`, и колонка, что не влезает в область таблицы, уходит под следующую. Колесо мыши листает колонки, под строками стоит `ScrollBar` — та же полоса, что у `ScrollViewer`, — пока колонки не помещаются, и полосу можно тащить мышью. Заголовки колонок листаются вместе с ячейками, а полоса заголовков стоит на месте.

**Что изменилось в API.** Прокрутка таблицы теперь двуосевая, как у `ScrollViewer`: `scrollTo` и `scrollBy` принимают `horizontal` и `vertical`, а у контрола есть `horizontalOffset`, `maxHorizontalOffset`, `canScrollHorizontally`, `horizontalScrollBar` и `isHorizontalScrollBarVisible`. Полоса строк называется `verticalScrollBar`, а полоса колонок — `horizontalScrollBar`.

**Что сохранилось.** Сортировка и выбор не сломались: прокрутка вбок не меняет порядок строк и не отнимает выбор, а номера видимых строк остаются номерами модели выделения.

**Как это устроено.** Место колонок считается от края области таблицы и сдвигается на смещение по горизонтали; в дереве справа налево колонки стоят с правого края, а смещение считается от него. Обе полосы отнимают место у области таблицы, поэтому при измерении таблица считает место в четыре прохода: полоса строк сужает область колонок, а полоса колонок сужает область строк.

**Что проверено.** `test/data_grid_test.dart` — сорок два теста: полоса колонок не стоит, пока колонки помещаются, полоса колонок стоит и колонки листаются вбок колесом мыши, листание вбок ограничено последней колонкой, горизонтальная полоса двигает колонки, заголовки и ячейки едут вместе с колонками, выбор остаётся при своём ряду, а полосы таблицы не стоят друг на друге. Пример `example/native_data_grid.dart` проверяет в smoke-режиме, что таблица листает вбок и что выбор при этом не пропадает. Гейт дерева: анализатор чист, форматирование чистое, 1187 обычных тестов и 92 native — зелёные.

### 2026-12-12 — этап 48: прокрутка вверх не роняет таблицу

**Что было.** Колесо вверх у самого верха таблицы роняло приложение: `scrollBy` складывал смещение с расстоянием и передавал в `scrollTo` отрицательное число, а `scrollTo` на отрицательное смещение бросает исключение — так же, как `ScrollViewer` бросает его на минус в аргументе. Колесо настоящего устройства даёт долю строки (около 28,4 пункта за щелчок), поэтому падение случалось часто.

**Что сделано.** `scrollBy` зажимает смещение в ноль перед тем, как звать `scrollTo`, — так же, как это делает `ScrollViewer`. Листание вверх у верха таблицы теперь ничего не делает, а не роняет программу. `scrollTo` остался строгим: программа, что задаёт отрицательное смещение, получает исключение, потому что это ошибка программы, а не колесо мыши.

**Что проверено.** `test/data_grid_test.dart` — тридцать три теста: листание вверх у верха таблицы ничего не делает, колесо вверх у верха таблицы ничего не делает, колесо листает строки на долю строки (28,4 пункта). Пример `example/native_data_grid.dart` проверяет в smoke-режиме, что колесо вверх у верха таблицы ничего не делает. Гейт дерева: анализатор чист, форматирование чисто, 1178 обычных тестов и 92 native — зелёные.

### 2026-12-12 — этап 47: прокрутка таблицы

Таблица не листалась: слой 2 обещал её пунктом 28 §7.1, но прокрутка не входила в первый шаг.

**Что сделано.** У `DataGrid` своя вертикальная прокрутка: полоса заголовков стоит на месте, а строки ходят под ней. Колесо мыши листает строки, справа у строк стоит `ScrollBar` — та же полоса, что у `ScrollViewer` и у `TextArea`, — пока строки не помещаются в область таблицы, и полосу можно тащить мышью. `Page Up` и `Page Down` ходят по выбору на страницу.

**Что сохранилось.** Сортировка и выбор не сломались: листание не меняет порядок строк (порядок задаёт сортировка), а номера модели выделения остаются номерами видимых строк, поэтому выбранная строка остаётся выбранной при любом листании. Выбранная строка ещё и остаётся в видимой части таблицы: при смене выбора таблица подкручивается к ней, как курсор дерева GTK.

**Как это устроено.** Область таблицы — это то место, которое дал родитель, поэтому программа ограничивает высоту (`maxHeight`), а окно отдаёт своему содержимому всю высоту. Смещение (`verticalOffset`), `scrollTo`, `scrollBy` и `maxVerticalOffset` — свойства контрола, поэтому программа может листать таблицу сама. Полоса прокрутки — часть контрола (`verticalScrollBar`): шаблон может поставить её сам, а без шаблона рисует контрол. Строки рисуются только те, что стоят в области таблицы, и обрезаются по ней.

**Что проверено.** `test/data_grid_test.dart` — тридцать тестов (было девятнадцать): полоса не показывается, когда строки помещаются, и показывается, когда не помещаются, колесо листает строки, листание ограничено последней строкой, полоса прокрутки двигает строки, строки ходят под полосой заголовков, порядок строк не меняется при листании и при сортировке, выбранная строка остаётся в видимой части таблицы и не теряется при листании, `Page Up` и `Page Down` ходят по выбору на страницу. Пример `example/native_data_grid.dart` показывает таблицу с двенадцатью строками и полосой прокрутки, а smoke-режим проверяет, что полоса показалась, что колесо листает строки и что выбор при этом остался. Гейт дерева: анализатор чист, форматирование чисто, 1175 обычных тестов и 92 native — зелёные.

**Что дальше.** Дальше по этой дороге — слой 3: `WrapPanel`, `Canvas`, `UniformGrid` и `Splitter`. В таблице осталось: свои виджеты в ячейках и горизонтальная прокрутка (п. 39 §4).

### 2026-12-12 — этап 46: таблица с колонками

В тетради не было таблицы: слой 2 обещал её пунктом 28 §7.1, и образцом были
`GtkColumnView` в GTK4 и таблица в BlueprintJS.

**Что сделано.** `DataGrid` и `DataGridColumn` (`lib/src/data_grid.dart`) —
таблица как список с несколькими колонками. Колонки задаёт программа: заголовок,
ширина, значение ячейки и, если колонку можно сортировать, ключ сортировки
(`sortKey`) или свой компаратор (`comparator`). Контрол рисует и полосу заголовков,
и строки сам, поэтому программа не строит их руками.

Сортировка — это перестановка видимых строк, а не отдельная копия модели: номера
модели выделения остаются номерами видимых строк, поэтому выбранные строки
остаются выбранными при сортировке. Клик по заголовку ставит строки в порядок
колонки, следующий клик переворачивает порядок, а метка справа от заголовка показывает
сторону сортировки. Слушатель `addSortChangedListener` слышит о смене сортировки.

Выбор — тот же `SelectionModel`, что у списка, и та же цепочка моделей: `ListModel`
→ `FilterModel` → `SelectionModel`. Клик по строке выбирает её, стрелки и `Home`/`End`
ходят по строкам в порядке сортировки, `Shift` со стрелками расширяет выбор,
`Space` и `Enter` выбирают выбранную строку, а кольцо фокуса стоит вокруг неё.

Тема красит таблицу через свойства контрола (`labelColor`, `headerLabelColor`,
`headerBackgroundColor`, `selectionColor`, `hoverColor`, `dividerColor`, `sortIndicatorColor`)
и через новый тип `data-grid` в таблице стилей; тем Blueprint (светлая и тёмная)
и Aqua добавлены правила для таблицы.

**Что проверено.** `test/data_grid_test.dart` — девятнадцать тестов: таблица
показывает заголовки колонок и ячейки, показывает строки модели фильтра, клик по
заголовку сортирует строки, второй клик переворачивает порядок, метка сортировки
рисуется, колонка без ключа сортировки не сортирует, слушатель слышит о смене
сортировки, клик по строке выбирает её, стрелки ходят по строкам, выбранная строка
остаётся выбранной при сортировке, таблица следует за моделью, выбор едет вместе
со строками, выбранная строка красится цветом выбора, кольцо фокуса стоит вокруг
выбранной строки, а таблица — список в дереве семантики. Пример `example/native_data_grid.dart`
показывает таблицу в теме Blueprint, а smoke-режим проверяет, что тема дошла до
таблицы, что клик отсортировал строки и что клик выбрал строку. Гейт дерева: анализатор
чист, форматирование чисто, 1164 обычных теста и 92 native — зелёные.

**Что дальше.** Дальше по этой дороге — слой 3: `WrapPanel`, `Canvas`, `UniformGrid` и
`Splitter`. В таблице осталось: прокрутка длинной таблицы и свои виджеты в ячейках
(п. 39 §4).

### 2026-12-12 — этап 45: вкладки с заголовками

В тетради не было вкладок: слой 2 обещал их пунктом 27 §7.1, и тема
Blueprint с GTK4 были образцом.

**Что сделано.** `TabControl` и `Tab` (`lib/src/tab_control.dart`) — страницы
тетради под своими заголовками, как в GTK4 (`GtkNotebook`) и как в BlueprintJS
(`Tabs` и `Tab`). Страница держит своё содержимое и данные своего заголовка:
заголовок и имя иконки в теме иконок. Заголовки рисует сам контрол, поэтому
программа не строит их вручную, а тема красит их через свойства контрола:
`labelColor`, `selectedLabelColor`, `underlineColor` и `dividerColor`.

Выбор страницы сделано кликом по заголовку и клавиатурой: стрелки ходят по
страницам, когда у контрола фокус, а `Page Up` и `Page Down` ходят по ним
всегда. Место заголовков задаёт свойство `tabPosition`: `top`, `bottom`,
`left`, `right`, — у GTK4 заголовки умеют стоять с любой стороны. Свой layout
заголовков — свой: контрол меряет и расставляет заголовки сам, а место
каждого заголовка отдаёт методом `headerRect`, а место всей полосы — свойством
`tabArea`.

Таблица стилей узнала тип `tab-control`, поэтому тема красит заголовки
правилом, а тем Blueprint и Aqua добавлены правила для заголовков: заголовок
берёт цвет текста программы, а линия под выбранным заголовком — цвет акцента
темы.

**Что проверено.** `test/tab_control_test.dart` — четырнадцать тестов: контрол
показывает содержимое выбранной страницы, заголовки всех страниц рисуются,
клик по заголовку выбирает страницу, выбранная страница знает, что она
выбрана, слушатель слышит о смене страницы, `Page Up` и `Page Down` ходят по
страницам, стрелки ходят по страницам у focused контрола, иконка заголовка
рисуется, линия под выбранным заголовком рисуется, полоса заголовков стоит
там, где говорит `tabPosition`, ушедшая страница уносит выбор с собой,
кольцо фокуса стоит вокруг заголовка выбранной страницы, а страницы — кнопки
в дереве семантики. Пример `example/native_tabs.dart` показывает тетрадь в
теме Blueprint, а smoke-режим проверяет, что тема дошла до заголовков и что
клик выбрал страницу. Гейт дерева: анализатор чист, форматирование чисто,
1145 обычных тестов и 92 native — зелёные.

**Что дальше.** Дальше по этой дороге — таблица (п. 28 §7.1), самая тяжёлая
часть слоя, и свои ресурсы пакета (п. 21 §7). Native-часть не менялась, ABI
осталась 13, поэтому дистрибуция `../duix-publish` не пересобиралась;
публикация остаётся за программистом:
`dart pub publish --directory ../duix-publish`.

### 2026-12-12 — этап 44: тема красит иконки

В тёмной теме Blueprint иконки оставались чёрными: тема красила текст, а
иконки брали свой цвет и оставались чёрными на тёмном фоне.

**Что сделано.** Таблица стилей узнала тип `icon`: правило `icon { color: ... }`
красит иконку так же, как текст программы, а правило с предком
(`button.intent-primary icon`) красит иконку кнопки по намерению этой кнопки.
Темы Blueprint (светлая и тёмная) и Aqua красят свои иконки, поэтому в тёмной
теме иконки светлые.

Кнопка больше не заливает иконку своим цветом: `iconColor` пуст по умолчанию,
и тогда иконка берёт цвет темы, а цвет, который поставила программа, сильнее
цвета темы.

**Что проверено.** `test/themed_icons_test.dart` — одиннадцать тестов: тема
красит иконку программы (светлая и тёмная темы Blueprint, тёмная тема Aqua),
иконка кнопки берёт цвет темы, иконка кнопки намерения белая, иконка кнопки
намерения с рамкой синяя, иконка в боксе внутри кнопки берёт цвет намерения,
цвет программы сильнее цвета темы, уход цвета программы возвращает цвет темы,
и иконка рисуется в цвете темы. Пример
`example/native_icons.dart` показывает иконки в тёмной теме Blueprint, а
smoke-режим проверяет, что иконка взяла цвет темы. Гейт дерева: анализатор
чист, форматирование чисто, 1130 обычных тестов и 92 native — зелёные.

**Что дальше.** Дальше по этой дороге — остальные начертания набора иконок,
если они понадобятся, и свои ресурсы пакета (п. 21 §7). Native-часть не
менялась, ABI осталась 13, поэтому дистрибуция `../duix-publish` не
пересобиралась; публикация остаётся за программистом:
`dart pub publish --directory ../duix-publish`.

### 2026-12-11 — этап 43: иконка в кнопке

Кнопка умела показывать текст, но не иконку: иконку приходилось класть в
бокс вручную.

**Что сделано.** У кнопки появились свойства `icon` (имя иконки в теме),
`iconSize` и `iconColor`. Кнопка с иконкой показывает иконку вместо своего
содержимого и рисует её по центру, а содержимое программы ждёт, пока иконка
не уйдёт, — как в GTK4, где `icon-name` заменяет ребёнка кнопки. Свойство
`programContent` отдаёт то самое содержимое, пока показывается иконка.

Кнопка с иконкой и с текстом — это программа сама: иконка и текст стоят в
боксе, как в Blueprint.

**Что проверено.** `test/button_icon_test.dart` — шесть тестов: кнопка
показывает иконку вместо содержимого, содержимое программы возвращается,
кнопка без иконки показывает своё содержимое, иконка рисуется, размер и цвет
иконки — свойства кнопки, иконка берёт картинку из темы. Пример
`example/native_icons.dart` показывает галерею иконок и кнопки с иконками, а
smoke-режим проверяет и то и другое. Гейт дерева: анализатор чист,
форматирование чисто, 1120 обычных теста и 92 native — зелёные.

**Что дальше.** Дальше по этой дороге — перенос данных между элементами
(п. 11 §7.1) и оставшиеся виджеты слоя 2. Native-часть не менялась, ABI
осталась 13, поэтому дистрибуция `../duix-publish` не пересобиралась;
публикация остаётся за программистом:
`dart pub publish --directory ../duix-publish`.

### 2026-12-11 — этап 42: набор иконок Phosphor

Набор иконок был нужен программе сразу, а в пакете его не было: иконку
приходилось рисовать самому.

**Что сделано.** Набор Phosphor (MIT) вложен в пакет: 1512 иконок в
начертании `regular`, 0,77 МБ разметки в `lib/src/icons/phosphor.dart`.
Публичная библиотека `package:duix/icons.dart` отдаёт карту `phosphorIcons`,
и набор живёт отдельно от ядра, поэтому программа без иконок его не таскает.
Скрипт `tool/generate_icons.py` собирает файл Dart из SVG-файлов набора, так
что остальные пять начертаний собираются той же командой. Лицензия MIT лежит
в `third_party/phosphor-icons`, и сборка дистрибуции копирует её вместе с
пакетом.

**Что проверено.** `test/phosphor_icons_test.dart` — семь тестов: в наборе
больше тысячи иконок, имена иконок без начертания, разметка иконки — это SVG
с viewBox 256×256, разборщик набора читает иконки, иконка берёт картинку из
темы, иконка берёт цвет контрола, иконка рисуется.

**Что дальше.** Дальше по этой дороге — иконка в кнопке (этап 43) и
остальные начертания набора, если они понадобятся.

### 2026-12-11 — этап 41: тема иконок

Картинка и иконка были одним и тем же: иконка — это маленькая картинка, а
картинку программа должна была принести сама. В GTK это два разных понятия,
и пункты 9 и 19 §7.1 просили иконки.

**Что сделано.** `IconTheme` (`lib/src/icon_theme.dart`) — тема именованных
иконок: имя ведёт к картинке, вес — к начертанию, а тема говорит о своих
изменениях, чтобы окно перерисовывало иконки. У окна своя тема, у программы
своя, и окно смотрит сначала на свою, — как с реестрами горячих клавиш.
`IconData` держит разметку иконки в нескольких начертаниях, `IconWeight` их
называет: thin, light, regular, bold, fill и duotone.

`Icon` теперь иконка темы, а не просто маленькая картинка: она называет
иконку (`iconName`), берёт её картинку из темы окна, стоит в квадрате
заданного размера и берёт цвет контрола, который её держит, — поэтому тема
красит иконки так же, как текст. Иконка с источником показывает свою
картинку, как раньше.

Разборщик SVG теперь учитывает атрибуты корня картинки: у набора Phosphor цвет
задан именно в корне (`fill="currentColor"`), и раньше он терялся. Разбор
принимает цвет `currentColor`, так что одна и та же разметка даёт картинку
любого цвета.

**Что проверено.** `test/icon_theme_test.dart` — одиннадцать тестов: тема
держит иконки по именам, отдаёт запасной вес, когда нет нужного, говорит о
своих изменениях, заменяет и убирает иконку, данные иконки держат несколько
начертаний; иконка берёт картинку из темы окна, иконка окна важнее иконки
программы, тема программы доходит до окна через приложение, иконка берёт
цвет контрола и рисуется.

**Что дальше.** Дальше по этой дороге — набор иконок (этап 42) и иконка в
кнопке (этап 43).

### 2026-12-11 — этап 40: стек отмены

Правка текста была необратимой: поле можно было испортить и нельзя было
вернуть. Пункт 9 §7.1 просил стек отмены.

**Что сделано.** `UndoStack` (`lib/src/undo_stack.dart`) — стек изменений, которые
можно отменить. Запись (`UndoRecord`) знает, как отменить своё изменение
(`undo`) и как вернуть его (`redo`), а две соседние записи могут слиться в одну
(`canMergeWith` и `mergeWith`), поэтому серия изменений одного вида становится
одним шагом отмены. Стек держит две ленты: изменения, которые можно отменить, и
изменения, которые можно повторить; новая правка выбрасывает те, что можно было
повторить, — как в любом редакторе. Стек говорит о своих изменениях, поэтому
программа может показать состояние отмены в меню или в кнопке.

Текстовый буфер (`lib/src/text_buffer.dart`) держит такой стек у себя и кладёт в
него каждую правку текста. Запись текста (`TextUndoRecord`) знает диапазон
текста, старый и новый текст и выделение до и после правки: отмена возвращает и
текст, и каретку. Откат идёт «сырым» методом буфера, который не пишет в стек,
иначе отмена отменяла бы саму себя. Буквы, что идут подряд, — один шаг отмены,
и удаления клавишей Backspace — тоже один шаг; текст вставки или вырезания —
шаг отдельный, а движение каретки кончает серию.

Поле текста и поле многострочного текста отменяют правку по Ctrl+Z и
возвращают её по Ctrl+Shift+Z. У них есть `canUndo`, `canRedo`, `undo()` и
`redo()`, а стек отдаётся наружу (`field.undoStack`), поэтому программа может
связать отмену с командой, а команду — с кнопкой или с пунктом меню.

**Что проверено.** `test/undo_stack_test.dart` — десять тестов ядра: пустой стек
молчит, отмена и повтор, порядок изменений, новая правка выбрасывает повтор,
слияние соседних записей, лимит стека, очистка и уведомления о изменениях.
`test/text_undo_test.dart` — восемнадцать тестов текста: отмена и повтор
правки, каретка на месте, серия букв и серия удалений как один шаг, движение
каретки кончает серию, отмена правки выделения, отмена текста, что задала
программа, лимит стека, вставка отдельным шагом, Ctrl+Z и Ctrl+Shift+Z в поле,
состояние поля, общий стек поля и буфера и двусторонняя связь. Пример
`example/native_undo_stack.dart` показывает поле, меню «Правка», кнопки отмены
и повтора и строку состояния, а smoke-режим проверяет меню, кнопки и горячие
клавиши. Гейт дерева: анализатор чист, форматирование чисто, 1093 обычных
теста и 92 native — зелёные.

**Что дальше.** Дальше по этой дороге — перенос данных между элементами (п. 11
§7.1) и оставшиеся виджеты слоя 2. Native-часть не менялась, ABI осталась 13,
поэтому дистрибуция `../duix-publish` не пересобиралась; публикация остаётся за
программистом: `dart pub publish --directory ../duix-publish`.

### 2026-12-11 — этап 39: форма указателя

Указатель был всегда один и тот же, поэтому интерфейс не показывал, где
нажатие имеет смысл. Пункт 10 §7.1 просил форму указателя.

**Что сделано.** `Cursor` (`lib/src/cursor.dart`) — формы, которые знает система:
стрелка, I-beam поля текста, рука над ссылкой, стрелки изменения размера в обе
стороны и по диагонали, перенос, часы, крест и запрет. Форма — наследуемое
свойство `UIElement.cursor`, как обрезка текста: значение родителя достаётся его
детям, поэтому I-beam поля текста доходит до частей поля, а рука ссылки — до
текста ссылки.

Окно следит за элементом под указателем и говорит хосту форму, которую надо
показать: форма меняется, когда указатель приходит над другим элементом, и когда
элемент под указателем берёт другую форму. Окно знает и текущую форму
(`window.cursor`), так что программа может показать её.

В native-части появилась `dui_window_set_cursor`: курсор системы делается один
раз и хранится в окне, поэтому смена формы ничего не стоит. ABI выросла до 13,
и библиотеки пересобраны для всех трёх платформ: Windows x64 локально, Linux x64
и macOS arm64 в прогоне CI 48777096394.

Поле текста, ссылка и граница сплит-view держат свои формы: I-beam, рука и
стрелки ширины.

**Что проверено.** `test/cursor_test.dart` — четырнадцать тестов: форма по
умолчанию, наследование формы, форма ребёнка важнее формы родителя, окно говорит
форму элемента под указателем, форма идёт за указателем, форма меняется вместе
с элементом, указатель над пустым местом берёт обычную стрелку, новое содержимое
окна берёт обычную стрелку, и формы контролов: поле текста, часть поля, ссылка,
граница сплит-view и кнопка. `test/native_abi_test.dart` проверяет функцию ABI:
все двенадцать форм ставятся, а неизвестная форма и пустое окно дают ошибку.
Пример `example/native_cursor.dart` показывает поле, ссылку, обычное место и
сплит-view и проверяет формы в smoke-режиме. Гейт дерева: анализатор чист,
форматирование чисто, 1065 обычных тестов и 92 native — зелёные.

**Что дальше.** Дальше по этой дороге — стек отмены (`UndoStack`, п. 9 §7.1) и
перенос данных между элементами (п. 11 §7.1). ABI выросла, поэтому дистрибуция
`../duix-publish` пересобрана с библиотеками трёх платформ, а публикация остаётся
за программистом: `dart pub publish --directory ../duix-publish`.

### 2026-12-11 — этап 38: меню программы

Меню приложения было в списке давно, но подсистемы команд ему не хватало: пункт
меню знал только свой текст и свой обработчик. Этап 37 дал команду и реестр
сочетаний окна, а теперь у программы есть реестр сочетаний на уровне всего
приложения.

**Что сделано.** `Application` (`lib/src/application.dart`) получил реестр
сочетаний программы (`Application.hotkeys`) и метод `attach(window)`: окно
получает тему программы и реестр её сочетаний. Окно смотрит свой реестр
первым, а реестр программы потом, — поэтому горячая клавиша окна заменяет
горячую клавишу программы. Окно рассказывает слушателям об изменении своих
сочетаний (`addHotkeyListener`), и пункт меню обновляет свой текст.

`MenuBar` и `MenuBarItem` (`lib/src/menu_bar.dart`) — полоса заголовков меню.
Заголовок держит своё меню (`Menu`) и открывает его под собой в popup-слое
окна. Открытое меню одно: нажатие на другой заголовок открывает его и закрывает
прежнее, а нажатие на тот же заголовок закрывает меню. Меню закрывается и само:
когда выбран пункт, когда указатель кликнул мимо или когда Escape закрыл popup.

Полоса ловит нажатие указателя в фазе `capture`, раньше цели события, — иначе
нажатие на другой заголовок не дошло бы до него: popup-слой окна забирает
каждый клик мимо открытого popup и сам его закрывает.

У заголовка может быть своя горячая клавиша (`Alt+F` открывает меню «Файл»).
Она живёт в реестре сочетаний окна, пока заголовок в окне, и снимается с него,
когда заголовок уходит. Команды пунктов живут в реестре сочетаний программы,
поэтому горячая клавиша работает в каждом окне, а пункт меню показывает
горячую клавишу, что на самом деле запускает его команду.

Тема красит полосу и её заголовки: в CSS есть типы `menu-bar` и
`menu-bar-item`.

**Что проверено.** `test/menu_bar_test.dart` — шестнадцать тестов: полоса
показывает заголовки, нажатие открывает меню под заголовком, нажатие на тот же
заголовок закрывает меню, нажатие на другой заголовок переключает меню, пункт
меню выполняет команду, клик мимо и Escape закрывают меню, выключенный
заголовок не открывает меню, горячая клавиша заголовка открывает меню и
снимается с окна, горячая клавиша окна важнее горячей клавиши программы, а
горячая клавиша программы работает в каждом окне и показывается в пункте меню.
Пример `example/native_menu_bar.dart` показывает меню программы с командами в
реестре приложения и проверяет это в smoke-режиме. Гейт дерева: анализатор
чист, форматирование чисто, 1051 обычных тестов и 91 native — зелёные.

**Что дальше.** Дальше по этой дороге — отмена правки (`UndoStack`, п. 9 §7.1)
и строка состояния внизу окна (`StatusBar`). Релиз не пересобирается на каждом
этапе: дистрибуция 0.4.0 собрана и ждёт публикации.

### 2026-12-11 — этап 37: команды и горячие клавиши

Действие программы было размазано по трём местам: обработчик клика кнопки,
обработчик выбора пункта меню и обработчик нажатия клавиш. Пункт 8 §7.1 просил
подсистему, которая собирает это в одно место.

**Что сделано.** `Command` (`lib/src/command.dart`) — действие программы:
`canExecute` говорит, может ли действие идти сейчас, `execute` выполняет его,
а `run` — сама работа, которую `execute` зовёт только когда действие может идти.
`CallbackCommand` — то же из callbacks программы. Команда говорит слушателям о
своём изменении (`notifyChanged()`), и контролы знают, что их состояние
изменилось.

`Hotkey` (`lib/src/hotkey.dart`) — сочетание клавиш: ключ и модификаторы.
`Hotkey.parse('Ctrl+Shift+S')` читает текст, главный модификатор — это Ctrl на
Windows и Linux и Command на Mac OS X, поэтому одна и та же строка работает на
всех системах. `HotkeyRegistry` — реестр сочетаний окна: у одного сочетания
одна команда, повторная привязка оставляет последнюю команду и говорит, какую
заменила, а реестр говорит слушателям о своих изменениях.

Кнопка, пункт меню и горячая клавиша окна работают с командой одинаково:
выполняют её, когда она может идти, и молчат, когда не может. Контрол команды,
которая не может идти, выключен: `isEnabled` берёт и состояние программы, и
состояние команды. Команда — это действие контрола, поэтому обработчики клика
кнопки с командой не зовутся, а состояние пункта меню с командой принадлежит
программе. Пункт меню показывает горячую клавишу, что на самом деле запускает
его команду, — если программа не написала свой текст, тот остаётся.

Клавиши клавиатуры получили свои имена: буквы и цифры сохраняют свои, а
именованные клавиши SDL получают свои (F1–F12, Home, Page Up, стрелки,
модификаторы). Без этого горячая клавиша `Ctrl+S` искала бы клавишу по номеру
SDL, и ни одна не нашлась бы. Клавиша Alt приходит с нажатием тоже.

**Что проверено.** `test/command_test.dart` — шестнадцать тестов: чтение
текста сочетания, имена модификаторов, отказ без ключа, текст сочетания на
экране, совпадение с нажатием, равенство сочетаний, команда и её молчание,
уведомление об изменении, реестр и его конфликты. `test/command_control_test.dart`
— четырнадцать тестов: горячая клавиша окна выполняет команду, поле окна
забирает нажатие раньше горячей клавиши, выключенная команда не берёт ничего,
кнопка выполняет команду и выключается вместе с ней, пункт меню выполняет
команду и показывает её горячую клавишу, а текст, что написала программа,
остаётся. Пример `example/native_commands.dart` показывает кнопку, пункт меню
и горячую клавишу одного действия и проверяет это в smoke-режиме. Гейт дерева:
анализатор чист, форматирование чисто, 1035 обычных тестов и 91 native —
зелёные.

**Что дальше.** Дальше по этой дороге — меню приложения (`MenuBar`) и реестр
сочетаний на уровне программы, а не окна, и отмена правки (`UndoStack`), о
которой п. 9 §7.1. Релиз не пересобирается на каждом этапе: дистрибуция 0.4.0
собрана и ждёт публикации.### 2026-12-09 — этап 34: `BreakpointView`

В GTK есть `AdwBreakpointView` — вид, что меняет состояние других виджетов, когда
достигнут брейкпойнт. В наборе такого вида не было.

**Что сделано.** `BreakpointCondition` (`lib/src/breakpoint.dart`) — условие на
размер окна: `maxWidth`, `minWidth`, `maxHeight`, `minHeight`. Условие по ширине
выполнено, пока ширина окна не больше значения, — как в libadwaita. `Breakpoint`
— условие и список сеттеров, `BreakpointSetter` — запись значения в свойство
другого виджета. Пока условие выполнено, сеттеры пишут свои значения; когда
условие перестало выполняться, свойства получают прежние значения обратно.
Значение сеттера должно иметь тип свойства: целое число подходит свойству
дробного числа (`300` → `300.0`), а слово — нет, и такой сеттер отвергается с
`ArgumentError`.

`BreakpointView` (`lib/src/breakpoint_view.dart`) — вид, что держит содержимое
окна и смотрит на размер окна. Окно рассказало о смене размера: `WindowHost`
получил `logicalSize` и `addSizeChangedListener`, а `Window` зовёт слушателей до
нового измерения дерева, — значение свойства меняется в том же кадре. Вид
смотрит на размер окна, а не на свой собственный: брейкпойнт принадлежит всему
окну. Два брейкпойнта, что пишут в одно свойство, не спорят: значение остаётся,
пока условие выполнено хотя бы у одного, и прежнее значение возвращается,
когда уходит последний.

**Что проверено.** `test/breakpoint_view_test.dart` — восемь тестов: условия по
ширине и высоте, смена состояния другого виджета, окно, что было узким с
самого начала, каждый брейкпойнт сам по себе, два брейкпойнта на одно
свойство, замена списка брейкпойнтов, отказ значению чужого типа и целое
число в свойство дробного. Пример `example/native_breakpoint_view.dart` показывает
сайдбар, что меняет ширину по брейкпойнту, и в smoke-режиме проверяет, что
ширина сайдбара меняется вместе с размером окна. Гейт дерева: анализатор
чист, форматирование чисто, 1005 обычных тестов и 91 native — зелёные.

**Что дальше.** Дальше по этой дороге — брейкпойнты по размеру самого вида, а не
окна, и условия по соотношению сторон.

### 2026-12-09 — этап 33: щелчок мимо плавающей панели

Плавающая панель сплит-view стоит поверх содержимого, и до сих пор её было не
прятать: щелчок мимо неё ничего не делал.

**Что сделано.** `SplitViewBase` (`lib/src/split_view_base.dart`) ловит пресс
указателя в фазе `capture` — раньше цели события. Щелчок вне панели убирает
панель, и щелчок до содержимого под ней не доходит: как и в popup-слое. Панель
узнаётся по `sizedRect` — прямоугольнику плавающей части.

Чтобы сплит-view увидел пресс своей части, части сплит-view стали его детьми:
раньше конструктор `SplitViewBase` клал части в поля напрямую, и у них не было
логического родителя, — событие части шло мимо сплит-view. Теперь конструктор
берёт части через `firstPane` и `secondPane`, как и их сеттеры, а `removeChild`
убирает часть, которую сняли.

**Что проверено.** Без исправления новые тесты падают: панель не убирается, а
щелчок доходит до содержимого. С исправлением они зелёные:
`test/navigation_split_view_test.dart` и `test/overlay_split_view_test.dart`
проверяют, что щелчок внутри панели её не трогает, щелчок снаружи убирает её, а
содержимое под панелью щелчка не видит. Гейт дерева: анализатор чист,
форматирование чисто, 1005 обычных тестов и 91 native — зелёные. Тесты буфера
обмена падают по внешней причине: буфер занят другим процессом, — на чистом
дереве без правок падает точно так же.

**Что дальше.** Щелчок мимо панели не доходит до содержимого — как в popup-слое.
Если понадобится другое поведение, чтобы содержимое под панелью получало
щелчок, это одна строка в `_pointerDown`.
### 2026-12-09 — этап 32: текст без комнаты не роняет окно

При живом ресайзе окно падало: «Could not create native text layout: Invalid text
layout arguments.». Панель сплит-view сжимается, когда окно уже, чем панель и комната
содержимого вместе (в `NavigationSplitView` это полоса 400–408 пикселей при сайдбаре
240), и текст кнопки в ней получает нулевую ширину. Нативный backend не строит
раскладку без ширины, и исключение уходило из колбэка SDL в цикл событий.

**Что сделано.** `TextRendering.textLayout()` и `namedTextLayout()` не спрашивают
backend о раскладке, когда комнаты нет: ширина не положительна или не число —
возвращается `EmptyTextLayout` (`lib/src/text_layout.dart`) с нулевым размером, и
текст не рисуется. Правило общее для набора: контрол без комнаты меряется в ноль и
не ломает окно. Правило доведено до всех путей: редактор текста
(`lib/src/text_editor.dart`) не спрашивает backend о раскладке, когда комнаты нет,
а нативный factory (`lib/src/native/native_text_layout.dart`) отдаёт пустую раскладку
вместо отказа. Пример `example/native_split_view.dart` получил в smoke-режиме шаг
сжатия до 405 пикселей, а `test/native_split_view_test.dart` проверяет живой backend.

**Что проверено.** Без исправления новый юнит-тест `test/label_layout_test.dart` падает
(метка без комнаты меряется в 52 пикселя вместо нуля, а backend вызван), а нативный
тест падает с той же ошибкой; с исправлением оба зелёные. Гейт дерева: анализатор чист,
форматирование чисто, 991 обычный тест, 90 native и 4 clipboard — зелёные. Смоук примера
проходит, и воспроизведение (сужение окна до 240 пикселей и растягивание обратно)
проходит целиком.

**Что дальше.** Дальше по этой дороге — отдельный контрол `Splitter` с произвольными
панелями и курсор изменения размера. Сплит-views идут в релиз 0.4.0, публикация
ручная.

### 2026-12-09 — этап 31: подготовка релиза 0.4.0 со сплит-видами

Версия 0.3.0 уже на pub.dev, а сплит-виды сделаны после неё. Релиз, в котором
они выйдут, — 0.4.0.

**Что сделано.** Версия пакета поднята до 0.4.0 в `pubspec.yaml`. В `CHANGELOG.md`
запись о сплит-видах переехала из секции `0.3.0` в новую секцию `0.4.0`, а секция
`0.3.0` осталась опубликованной. `python tools/package.py --dist --version 0.4.0`
пересобрал дистрибуцию `../duix-publish`: в ней `lib/src` с новыми виджетами,
`example/native_split_view.dart` и все гайды `doc/`. Native-библиотеки не менялись —
ABI 12, байты те же, — поэтому staging-комплект пересобран только под новое имя:
`build/release/artifacts/duix-staging-0.4.0.zip` с библиотеками трёх платформ и
`staging-manifest.json` с sha256 каждого файла и каждого архива; прежний `duix-staging-0.3.0.zip` убран.

**Почему 0.4.0, а не 0.3.0.** Версия 0.3.0 уже опубликована: pub.dev отдаёт
0.1.0, 0.2.0 и 0.3.0, и в опубликованном пакете сплит-видов нет — dartdoc не
знает класса `NavigationSplitView`. Это сказал и чекер релиза с `--online`:
версия 0.3.0 занята.

**Что проверено.** `python tools/release_check.py --online --gate` — все условия
релиза выполнены: версия 0.4.0 свободна на pub.dev, ABI 12 совпадает в исходниках
и в `tool/verify_published.dart`, все три библиотеки в staging новее коммита, что
поднял ABI, дерево чистое, анализатор и форматирование чистые. `dart pub publish
--dry-run --directory ../duix-publish` — 0 предупреждений, архив 28 МБ. `tool/verify_published.dart`
грузит библиотеку из папки дистрибуции: «dui_native ABI 12 loaded from ..., shaped width 93.4».

**Что дальше.** Публикация остаётся ручной: `dart pub publish --directory ../duix-publish`
под учётной записью pub.dev. Три платформенных архива в `build/release/artifacts/`
побайтно те же, что у 0.3.0 — native-библиотеки не менялись, — поэтому загружать
ли их в консоль снова, решает владелец.

### 2026-12-09 — этап 30: оверлей-сплит (`OverlaySplitView`)

Сплит-views — база современных приложений: окно с сайдбаром и содержимым
либо содержимое с панелью поверх. Оба вида делят одну механику, и она не должна
быть написана дважды.

**Что сделано.** `SplitViewBase` (`lib/src/split_view_base.dart`) — внутренняя
база обоих видов: две части, общая граница между ними, панель с изменяемой
шириной и тень под ней, анимация появления и ухода (200 мс, `easeOutCubic`),
хуки `isFloatingAt`, `hidesPanelWhenFloating`, `firstPaneHasTheWidth`,
`sizedWidth`, `minSizedWidth`, `maxSizedWidth` и `minOtherWidth`. База не
экспортируется из `lib/dui.dart`: публичный API набора — только два виджета.
`SplitHandle` (`lib/src/split_handle.dart`) — тонкая линия между частями с
полосой захвата в 8 пикселей; её тянут через `DragController`, и ширина панели
меняется с учётом минимальной и максимальной ширины и знака направления
раскладки. `OverlaySplitView` (`lib/src/overlay_split_view.dart`) — содержимое
занимает окно, а панель стоит у конца окна (`overlayWidth` 320,
`minOverlayWidth` 200, `maxOverlayWidth` 480, `minContentWidth` 360); окну не
хватает места — панель налезает на содержимое и остаётся видимой
(`hidesPanelWhenFloating` — false), `showOverlay()` и `hideOverlay()` двигают её.
Тема в стиле Blueprint красит оба вида через CSS: `background`,
`handle-color`, `shadow-color` и `shadow-blur`; зарегистрированы типы
`navigation-split-view` и `overlay-split-view`. Пример `example/native_split_view.dart`
показывает окно с сайдбаром и вложенной панелью поверх содержимого.

**Что проверено.** 9 тестов оверлея (`test/overlay_split_view_test.dart`) и 12
тестов навигационного сплита: ширина панели, границы минимума и максимума,
перетаскивание границы, схлопывание, налезание панели на содержимое,
анимация, зеркалирование в right-to-left. Гейт дерева: анализатор чист,
форматирование чисто, 990 обычных тестов, 89 native и 4 clipboard — зелёные.
Смоук примера проходит (`--smoke`), кадры окна сняты и просмотрены: в широком
окне сайдбар и панель стоят рядом с содержимым, в узком панель налезает на
страницу, а сайдбар спрятан.

**Что дальше.** Дальше по этой дороге — отдельный контрол `Splitter` с
произвольными панелями и курсор изменения размера (`Cursor` в §4). Слой 2
ждёт вкладок с заголовками и таблицы.

### 2026-12-09 — этап 29: навигационный сплит (`NavigationSplitView`)

Окно современного приложения делится на сайдбар и содержимое, и граница между
ними тянется указателем. В Adwaita это `AdwNavigationSplitView`, и набору
нужен такой же виджет.

**Что сделано.** `NavigationSplitView` (`lib/src/navigation_split_view.dart`) —
сайдбар стоит в начале окна, содержимое занимает остаток, граница между ними
тянется (`sidebarWidth` 240, `minSidebarWidth` 180, `maxSidebarWidth` 320,
`minContentWidth` 360). Окно уже контрольной точки (`breakpoint`, 400
пикселей) сворачивает сайдбар: тот прячется и появляется по `showSidebar()`
с анимацией, как в Adwaita; `hideSidebar()` увозит его. Сайдбар встаёт у
левого края в дереве с направлением слева направо и у правого края в дереве
с направлением справа налево.

**Что проверено.** 12 тестов (`test/navigation_split_view_test.dart`): ширина
сайдбара и её границы, перетаскивание границы указателем, схлопывание при
узком окне и по требованию программы, показ и скрытие панели, зеркалирование.
Гейт дерева зелёный, смоук примера проходит.

**Что дальше.** Следующий шаг — общая механика для двух видов сплит-view и
`OverlaySplitView`: панель поверх содержимого.


### 2026-12-09 — этап 28: подготовка релиза 0.3.0

Релиз 0.3.0 готовится по гайду `doc/release.md`. Native ABI вырос до 12, поэтому библиотеки всех платформ пересобраны: Windows x64 локально, Linux x64 и macOS arm64 — native-job в CI (прогон `48308627267`, все три задачи успешны).

**Что сделано.** Версия пакета поднята до 0.3.0 в `pubspec.yaml`, секция `Unreleased` в `CHANGELOG.md` стала секцией `0.3.0`. Артефакты CI разложены вручную в `build/dist/`: `linux-x64/libdui_native.so` (25 516 528 байт) и `macos-arm64/libdui_native.dylib` (19 781 376 байт); прежние библиотеки от 30.11 с ABI 7 убраны — они старее коммита `2dd9d8c`, что поднял ABI. `python tools/package.py --dist --version 0.3.0` собрал дистрибуцию `../duix-publish` с библиотеками трёх платформ и бандл Windows x64 с воспроизводимым архивом. Для ручной загрузки в консоль собраны архивы в `build/release/artifacts/`: по одному на платформу под именами артефактов CI (`native-windows-latest.zip`, `native-ubuntu-24.04.zip`, `native-macos-15.zip`) и общий `duix-staging-0.3.0.zip`, плюс `staging-manifest.json` с sha256 каждого файла и каждого архива.

**Что проверено.** `python tools/release_check.py --online --gate` — все условия релиза выполнены: версия 0.3.0 свободна на pub.dev (там последняя 0.2.0), ABI 12 совпадает в исходниках, в `tool/verify_published.dart` и в `doc/deployment.md`, все три библиотеки в staging новее коммита, что поднял ABI, анализатор чист, форматирование чисто. `dart pub publish --dry-run --directory ../duix-publish` — 0 предупреждений, архив 28 МБ. `tool/verify_published.dart` грузит библиотеку из папки дистрибуции: «dui_native ABI 12 loaded from ..., shaped width 93.4». Гейт дерева: 969 обычных тестов, 89 native, 4 clipboard, смоуки `native_scroll_viewer` и `native_toast` — зелёные. Чекер релиза на Windows не находил Dart SDK, потому что `dart` на PATH — это пакетный файл, а программа без полного пути системой не ищется; чекер теперь ищет программу сам.

**Что дальше.** Публикация остаётся ручной: `dart pub publish --directory ../duix-publish` под аккаунтом pub.dev и загрузка архивов `build/release/artifacts/` в консоль. После публикации — запись в журнал и тег `v0.3.0`, если он нужен: в 0.1.0 и 0.2.0 тегов не было.

### 2026-12-09 — этап 27: гайд по сборке релиза

Релиз упирается в вещи, которых нет в коде: библиотеки для Linux x64 и macOS arm64 собираются только в CI, их артефакты кладутся в staging руками, версия пакета живёт в `pubspec.yaml`, а не в аргументе скрипта, и опубликованный пакет 0.2.0 несёт две страницы гайдов из семи — `doc/usage.md`, `doc/app.md`, `doc/controls.md`, `doc/deployment.md` и `doc/roadmap.md` появились после его сборки, и ссылки README на pub.dev сейчас битые.

**Что сделано.** `doc/release.md` — runbook релиза: восемь шагов от поднятия версии до публикации, команда и проверка каждого шага, таблица «где что лежит» и девять ловушек (старый ABI на Linux и macOS, версия из флага `--version` вместо версии пакета, `publish_to: none`, артефакт CI недельной давности, macOS без window server, клипборд вне CI, папка `tool/` вне проверки формата в CI, язык пакета и стиль форматтера). `tools/release_check.py` — пре-флайт: читает источники и staging и печатает чек-лист условий релиза — версия пакета против заголовка CHANGELOG, ABI в C++, в Dart, в `tool/verify_published.dart` и в `doc/deployment.md`, наличие и свежесть библиотек в staging относительно коммита, что поднял ABI, чистота дерева; по `--online` — свободна ли версия на pub.dev, по `--gate` — анализатор и формат. Выход с кодом 1, если условие не выполнено.

**Что проверено.** `python tools/release_check.py` на текущем дереве: четыре условия не выполнены — открытая секция `Unreleased` в CHANGELOG, `tool/verify_published.dart` ждал ABI 6, библиотеки macos-arm64 и linux-x64 в staging от 30.11 (ABI 7) и старее коммита `2dd9d8c`, что поднял ABI до 12; предупреждения — ABI 9 в `doc/deployment.md` и непустое дерево. `tool/verify_published.dart` переведён на `NativeBindings.expectedAbiVersion`, `doc/deployment.md` — на ABI 12 и со ссылкой на гайд.

**Что дальше.** Сам релиз 0.3.0: поднять версию в `pubspec.yaml` и `CHANGELOG.md`, пересобрать библиотеки, разложить артефакты CI в `build/dist/`, собрать дистрибуцию и опубликовать. Порядок и команды — в `doc/release.md`.

### 2026-12-09 — этап 26: тень вчетверо меньше

Тень фигуры в native-задней части рисуется в полном разрешении окна:
`SkMaskFilter::MakeBlur` размывает силуэт фигуры по всей её площади. Карточка
2464×300 пикселей стоила 30 мс, и цену эту платит каждый, кто рисует карточку
без кэша, — а кэш берёт её только за первую отрисовку.

**Что сделано.** Тень рисуется на поверхности вчетверо меньше: силуэт фигуры
ложится в неё с масштабом 1/4, размытие делится на четыре, а готовая картинка
растягивается обратно билинейно. Поверхность тени живёт в окне и растёт вместе с
тенью, поэтому кадр не создаёт поверхность на каждую тень. Тень растягивается
только туда, где её видно, — в рамку вокруг фигуры: фигура закрывает пиксели под
собой, а тянуть тень под ней незачем.

**Что пришлось починить.** Одного уменьшения вчетверо не хватило: растяжение
всей площади фигуры стоит столько же, сколько экономит размытие (30 мс → 30 мс),
потому что каждый пиксель всё равно пишется. Рамка вокруг фигуры — в 30 раз
меньше пикселей — и дала выигрыш. Фигура, что пропускает пиксели под собой,
оставляет тень в полном размере: под прозрачной фигурой тень видна. Ореол и
контур не уменьшаются: тонкий контур в четвертинном размере рассыпался бы.
Фигура меньше 16 пикселей оставляет тень в полном размере: в четвертинном
размере она потеряла бы форму. У скруглённой фигуры углы получают свою
часть: фигура уходит от угла своего прямоугольника, и тень видна между
кривой и углом, — а обрез этой части лежит внутри фигуры, где фигура его
закрывает.

**Что поменялось для программы.** Мягкий край тени стал на пару единиц цвета
шире: тень в четвертинном размере размывается вчетверо слабее. Кэш и рисунок
фигуры не изменились: native ABI остался версии 12, сборка со старой библиотекой
грузится.

**Проверки.** `dart analyze` — без замечаний. Формат — без изменений. `dart test
--exclude-tags clipboard,native` — 969 тестов. `dart test --tags native
--exclude-tags clipboard` — 89 тестов. `dart test --tags clipboard` — 4 теста.
Новый тест `test/native_shadow_test.dart` проверяет, что тень стоит вокруг фигуры
(пиксели рядом с фигурой темнее фона, середина фигуры — её цвет) и что тень
полупрозрачной фигуры остаётся под ней. Тест `test/native_shape_cache_test.dart`
проверяет, что кэшированная фигура и та же фигура без кэша расходятся не больше
чем на две единицы цвета: тень в кэше и тень при прямой отрисовке считаются
одинаково, а мягкий край тени округляется ещё раз. Замер: карточка 2464×300
пикселей с тенью — 32.5 мс → 4.5 мс на кадр (замер живёт в
`tool/native_shadow_benchmark.dart`); страница настроек в теме Blueprint без
кэша — 140 мс → 24 мс на кадр; профиль тени у края карточки совпадает с прежним
с точностью до шести единиц цвета из 255.

**Что дальше.** Кэш можно готовить заранее, до первого кадра, чтобы первая
отрисовка страницы не платила за тени.

### 2026-12-09 — этап 25: кэш рисунков и прокрутка страницы

Прокрутка страницы в native-задней части дёргалась, и сильнее всего в темах Blueprint и Aqua: темы рисуют карточки, кнопки и поля с тенью, а размытие тени стоит дорого. Разбор кадра показал, что дело не в самой прокрутке, а в кэше рисунков: тень карточки во всю ширину окна перерисовывалась в каждом кадре, а при прокрутке дробным шагом (так двигается ручка полосы прокрутки) кэш промахивался по каждой фигуре страницы.

**Что сделано.** Картинка фигуры больше не ограничена размером окна: раньше карточка, что шире окна, в кэш не влезала и рисовалась с тенью заново в каждом кадре. Кэш вытесняет рисунок, что нужен меньше всех, а не очищается целиком, — иначе движущаяся ручка полосы вытесняла бы рисунки остальных фигур. Бюджет кэша растёт вместе с окном. Содержимое прокрутки ложится на пиксели экрана, поэтому при прокрутке дробным шагом фигуры страницы не меняют свою дробную часть и берут те же рисунки. В native ABI появились счётчики кэша (`dui_window_shape_cache_stats`, `SdlSkiaHost.shapeCacheStatsFor`): сколько фигур нарисовано, сколько взяли рисунок из кэша, сколько промахнулись, сколько нарисовано сразу и сколько рисунков выпало.

**Что пришлось починить.** Тень карточки 1228×397 пикселей рисуется 19 мс — размытие идёт по всей площади фигуры, хотя тень видна только по краям. Рисунок кэша считает эту цену один раз, но фигура, что не влезает в кэш, платит её в каждом кадре. Кэш теперь берёт такую фигуру с собой, и страница перестаёт стоить дороже кадра.

**Что поменялось для программы.** Смещение прокрутки осталось точным, но содержимое прокрутки ложится на пиксели экрана и может отставать от смещения на долю пикселя. native ABI вырос до 12: сборка со старой библиотекой не загрузится.

**Проверки.** `dart analyze` — без замечаний. Формат — без изменений. `dart test --exclude-tags clipboard,native` — 969 тестов. `dart test --tags native --exclude-tags clipboard` — 85 тестов. `dart test --tags clipboard` — 4 теста. Тест `test/native_scroll_viewer_test.dart` проверяет страницу с шапкой, подвалом и карточками в темах Blueprint и Aqua: фигуры страницы берут рисунки из кэша, пока страница едет (в том числе дробным шагом, как при перетаскивании ручки полосы), ни одна фигура не рисуется сразу, и кэш не начинает с нуля. Без починки тест падает: фигуры, что шире окна, рисуются сразу (18 за прокрутку), а при прокрутке дробным шагом кэш промахивается по каждой фигуре (66 промахов). Замер растра страницы настроек: 21.6 мс на кадр → 7.7 мс в теме Blueprint, 102 мс → 8.8 мс при прокрутке дробным шагом.

**Что дальше.** Тень рисуется в полном разрешении окна, и первая отрисовка большой карточки стоит 10–20 мс; тень можно рисовать вчетверо меньшим размером и растягивать (тень — мягкая картинка, разницы не видно), а кэш — готовить заранее, до первого кадра.

### 2026-12-08 — этап 24: стопка тостов и приоритет

Слой тостов показывал один тост за раз: тост, что приходил, пока другой на экране, ждал в очереди. В новых версиях libadwaita тосты стоят стопкой, а у тоста есть приоритет: тост с высоким приоритетом показывается сразу и вытесняет предыдущий в очередь. Пункт 38 §4 висел на этом.

**Что сделано.** Появился `ToastPriority` (`lib/src/toast_priority.dart`) — `normal` и `high` — и свойство `Toast.priority`. Слой тостов теперь держит стопку видимых тостов: новый тост встаёт вниз, а те, что были раньше, поднимаются над ним, так что на экране видно несколько тостов сразу (`maxVisibleToasts`, три по умолчанию, `stackGap` — зазор между тостами стопки). У каждого тоста стопки своё время. Тост, что пришёл, когда стопка полна, ждёт в очереди; место в очереди берёт тост с высоким приоритетом — он приходит сразу и занимает место самого старого тоста стопки, а тот уходит в очередь. Escape убирает новейший тост стопки.

**Что пришлось починить.** Место тоста в стопке считается до раскладки, а не в ней: иначе тосты начинали бы двигаться только после того, как окно перерисовалось, и стопка прыгала бы вместо того, чтобы ехать. Тост меряется сразу, как только попадает в слой, — от его высоты зависит место тех тостов, что стоят над ним.

**Что поменялось для программы.** `ToastOverlay` показывает несколько тостов сразу, а не по одному: программа, что полагалась на «один тост на экране», теперь видит стопку. Появились `ToastOverlay.visibleToasts` (видимые тосты, новейший первым), `ToastOverlay.maxVisibleToasts` и `ToastOverlay.stackGap`, а у тоста — `Toast.priority`. `currentToast` и `queuedToasts` остались, но `currentToast` теперь показывает новейший тост стопки.

**Проверки.** `dart analyze` — без замечаний. Формат — без изменений. `dart test --exclude-tags clipboard,native` — 969 тестов. `dart test --tags native --exclude-tags clipboard` — 84 теста. `dart test --tags clipboard` — 4 теста. Новый тест `test/toast_test.dart` проверяет: тосты стоят стопкой, новый снизу, старые над ним, с зазором стопки; стопка полна — тост ждёт в очереди и приходит, когда место освобождается; тост с высоким приоритетом приходит сразу и занимает место самого старого тоста; у каждого тоста стопки своё время, а тост, что показали снова, начинает время заново; Escape убирает новейший тост. Смоук `example/native_toast.dart` проходит: он проверяет стопку, её зазор и тост с высоким приоритетом. Стопка снята на скриншот в светлой и тёмной темах Blueprint: три карточки стоят одна над другой, с тенью, заголовком, описанием, синей кнопкой действия и знаком закрытия.

**Что дальше.** Тост не объявляет себя программе чтения с экрана, не берёт свой заголовок и не переносит текст на вторую строку (п. 38 §4).

### 2026-12-08 — этап 23: наложение, тост и слой тостов

В наборе не было контейнера, что кладёт детей друг на друга, и не было короткого уведомления. Popup-слой открывает всплывающее окно над содержимым окна, но это окно живёт отдельно от содержимого и уходит за пределы окна.

**Что сделано.** Появился `Overlay` (`lib/src/overlay.dart`) — контейнер по образцу `GtkOverlay`: первый потомок занимает всю область, остальные лежат поверх него, и каждый наложение стоит там, куда говорит его выравнивание. Появились `Toast` и `ToastOverlay` (`lib/src/toast.dart`) — карточка-уведомление по образцу `AdwToast` и слой, что показывает такие карточки над содержимым окна: тост выезжает снизу, живёт своё время и уходит, следующий тост очереди встаёт на его место, а Escape убирает текущий. Тост — карточка темы: у него есть тело, рамка, тень и скругление, а тема Blueprint красит его в светлой и тёмной темах. Появился тип CSS `toast` со свойствами `background`, `border-color`, `border-width`, `border-radius`, `padding` и `look`.

**Что поменялось для программы.** У старого кода новых обязательств нет: `Overlay`, `Toast` и `ToastOverlay` — новые виджеты. Тост держит заголовок, необязательное описание и необязательную кнопку действия; кнопка действия — настоящая кнопка набора, а знак в конце карточки закрывает тост. Слой тостов держит содержимое окна и показывает тосты поверх него.

**Проверки.** `dart analyze` — без замечаний. Формат — без изменений. Новый тест `test/overlay_test.dart` проверяет: `dart test --exclude-tags clipboard,native` — 961 тестов. `dart test --tags native --exclude-tags clipboard` — 84 теста. `dart test --tags clipboard` — 4 теста. главный потомок занимает всю область, наложение стоит в начале области и держит свой размер, выравнивание говорит, где оно стоит, а верхнее наложение забирает пресс под собой. Новый тест `test/toast_test.dart` проверяет: Растянутое наложение занимает всю область, а в дереве справа налево наложение встаёт у правого края. тост показывает заголовок, описание и кнопку, знак в конце карточки закрывает тост; описание стоит под заголовком, а кнопка действия — в конце карточки; тема Blueprint красит тост карточкой с тенью, рамкой и скруглением, заголовок тоста крупнее текста программы, а описание серее; карточка рисуется; нажатие кнопки действия вызывает действие; тост стоит внизу области в середине и выезжает из-под нижнего края; тост, что ждёт, приходит после первого; Escape и время тоста убирают его, а программа слышит об уходе тоста. Смоук примера В дереве справа налево текст тоста стоит у правого края карточки, а кнопки — у левого. `example/native_toast.dart` проходит. Вид тоста снят на скриншот в светлой и тёмной темах Blueprint: карточка с тенью, заголовок, серое описание, синяя кнопка действия и знак в конце.

### 2026-12-08 — этап 22: список и дерево на контроллерах

Список и дерево отвечали на нажатие сами: обработчик `pointerDown` висел на элементе, строка выбиралась при нажатии, и щелчок говорился тоже при нажатии. Новая система событий и контроллеров (этапы 15–18) дала для этого готовые части — жест щелчка, контроллер движения указателя и контроллер с фазой, — но список и дерево на них не перешли: жест, висящий на контейнере, не начинался на нажатии на строку, потому что нажатие принадлежало тексту внутри строки.

**Что сделано.** Контейнер теперь может объявить, что отвечает на пресс своих детей: `UIElement.takesPressOfChildren`. Жест и контроллер перетаскивания начинаются на прессе потомка, когда элемент это объявил, — а пресс контрола, который отвечает на пресс сам, принадлежит ему, а не списку: так отвечают кнопка, поле и поле с выпадающим списком. Появился общий миксин `ItemPointer<T>` (`lib/src/item_pointer.dart`): он даёт списку и дереву жест щелчка и контроллер движения указателя. Теперь нажатие выбирает строку, отпускание говорит о щелчке (а второе нажатие — о двойном щелчке), и строка под указателем подсвечивается: новое свойство `hoverColor` у списка и дерева, CSS-свойство `hover-color` и правила темы Blueprint.

**Что поменялось для программы.** Щелчок теперь приходит при отпускании указателя, а не при нажатии, — так же, как в GTK. Выбор строки остался при нажатии. Маркер дерева по-прежнему открывает узел при нажатии и не выбирает узел. Клавиатура списка и дерева переехала в контроллер с фазой цели.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 937 тестов. `dart test --tags native --exclude-tags clipboard` — 84 теста. Формат — без изменений. Смоуки тем Theme, Blueprint и Aqua проходят, смоуки примеров списка, дерева и поля с выпадающим списком проходят. Новый тест `test/item_pointer_test.dart` проверяет: нажатие выбирает строку, отпускание говорит о щелчке, отпускание вне списка не говорит ничего, строка под указателем подсвечивается, пресс кнопки внутри строки не выбирает строку, дерево говорит о щелчке узла. Подсветку и новые правила темы видно глазами: окно со списком и деревом в теме Blueprint снято на скриншот, и строка под указателем стоит светлой полосой.

**Что дальше.** Список и дерево не умеют переставлять предметы перетаскиванием: для этого нужен жест перетаскивания на строках и общий протокол переноса между деревьями, а его в duix нет (п. 37 §4).

### 2026-12-08 — этап 21: обрезка текста (ellipsize)

Длинный текст в кнопке уезжал за её край: кнопка мерила содержимое как есть, и текст вылезал наружу. В GTK у текста есть режим обрезки — `GtkEllipsizeMode` (`none`, `start`, `middle`, `end`), — и метка включает его классами стиля `.start`, `.middle` и `.end`. У duix такого свойства не было.

**Что сделано.** Появился `Ellipsize` (`lib/src/ellipsize.dart`) — `none`, `start`, `middle` и `end` — и наследуемое свойство `UIElement.ellipsize`. Значение кнопки достаётся её метке, а своё значение метки важнее наследованного, — как и у направления раскладки. Текст, что не влезает в комнату, режется по первой строке и укорачивается до одной строки, а «…» (U+2026) встаёт на место отрезанной части: в начале, в середине или в конце. Свойство `ellipsize` есть и в CSS (на типе `control`), поэтому тема может написать правило `button.end label { ellipsize: end; }` — тем способом, каким GTK решает это классами стиля.

**Что пришлось починить.** В native backend обрезки не было вовсе: SkParagraph умеет только обрезку в конце, а `SkTextUtils::ellipsize` в Skia m148 уже нет. Срез сделан по кластерам абзаца: `visit()` даёт смещения кластеров, ширины берутся из `getRectsForRange`, а точка среза ищется двоичным поиском по порогу — поэтому срез не рвёт буквы. Там же нашлись две ошибки: текст, что влезает в комнату, всё равно брал «…», а в середине текст брался дважды. Теперь текст, что влезает, остаётся целым, а хвост в середине начинается за головой. Обе ошибки нашлись глазами: окно с четырьмя кнопками в четырёх режимах было снято на скриншот, и по нему видно, где стоит «…».

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 930 тестов. `dart test --tags native --exclude-tags clipboard` — 84 теста. Формат — без изменений. Смоуки тем Theme, Blueprint и Aqua проходят. Native-тест `test/native_ellipsize_test.dart` смотрит на метрики раскладки и на пиксели окна: обрезанный текст влезает в комнату и стоит на одной строке, текст без обрезки переносится на несколько строк, текст, что влезает, не берёт «…», срез в середине не берёт текст дважды, а три способа среза рисуют три разные картинки.

**Что дальше.** В GTK режим обрезки — это класс стиля (`.start`, `.middle`, `.end`), а у duix — свойство: тема может написать правило на любой класс, но самих классов `.start`, `.middle` и `.end` у контролов нет (п. 36 §4). Дальше по этой дороге — обрезка в несколько строк: сейчас текст, что не влезает, становится одной строкой, а GTK умеет оставлять и вторую.

### 2026-12-08 — этап 20: варианты кнопки

У кнопки был один вид: заливка темы, рамка темы и тень темы. У кнопок Blueprint есть три — solid, outline и minimal, — и у GTK то же самое с другой стороны: стиль кнопки (`.flat`, `.suggested-action`) и форма её рамки (`.pill`, `.circular`) решают те же задачи, что варианты Blueprint. Своего варианта у duix не было.

**Что сделано.** Появился `ButtonVariant` (`lib/src/button_variant.dart`) — `solid`, `outline` и `minimal` — и свойство `Button.variant`. Вариант — это класс CSS в таблице стилей темы, поэтому вид варианта решает тема, а не виджет: кнопка сама вешает класс своего варианта (`variant-outline`, `variant-minimal`) и снимает чужие, как это делают классы намерений `intent-*`. Solid — это кнопка темы самой, поэтому класса у него нет, и правила намерений работают как раньше. Правило темы может назвать пару «намерение + вариант» (`button.intent-primary.variant-outline`), и такая пара весит больше обоих правил по отдельности, поэтому порядок правил в таблице на результат не влияет.

**Что пришлось починить.** Правило CSS может назвать предка — `button.intent-primary label` красит текст кнопки, — но смена класса переоценивала правила только самого элемента: текст кнопки оставался старым, пока окно не перерисуют. Теперь элемент, у которого сменился класс или id, переоценивает правила и своих потомков. Заодно это чинит то же самое и для намерений: смена класса намерения на живой кнопке теперь красит и её текст.

**Кнопка окна.** Пульс красит заливку, поэтому кнопке по умолчанию без solid-варианта нечего пульсировать: она берёт заливку темы (прозрачную у outline и minimal) и не пульсирует. Форма рамки осталась свойством кнопки (`cornerRadius`) — как и в GTK, где стиль и форма — разные вещи.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 922 теста. `dart test --tags native --exclude-tags clipboard` — 79 тестов. Формат — без изменений. Смоуки тем Theme, Blueprint и Aqua проходят; смоук Blueprint проверяет, что outline-кнопка осталась без заливки и с синей рамкой, а minimal — без рамки, и что ряд кнопок помещается в окно. Варианты проверены и по пикселям окна: native-тест `test/native_button_variant_test.dart` смотрит, что у minimal-кнопки синего намерения нет вовсе, у outline-кнопки есть только рамка, а solid-кнопка залита синим.

**Что дальше.** Вариант — это класс CSS, поэтому тема держит правило на каждую пару «намерение + вариант»: у темы Blueprint четыре намерения и два варианта, и это сорок четыре правила на тему (п. 35 §4). Дальше по этой дороге — токены намерений, чтобы правило брало цвет из токена, а не писало его руками.

### 2026-12-08 — этап 19: смена темы перерисовывает текст

Текст не менял цвет вместе с темой: после смены темы окно брало новый фон и новый вид контролов, а буквы оставались в старом цвете — и только перемещение или ресайз окна приводили их в порядок, причём в первом же кадре.

**Что было не так.** Цвет доходил до текста, но не до пикселей: значение цвета менялось, и рисующая команда несла новый цвет, — а на экране оставался старый. Причина в SkParagraph: абзац держит текстовый блоб, и цвет блоба запекается в него один раз, при первой отрисовке. Дальше абзац рисует тот же блоб, поэтому `updateForegroundPaint` менял стиль абзаца, но не трогал уже построенный блок. Смена темы красила фон окна и фигуры контролов (они рисуются краской при каждой отрисовке), а текст оставался в старом цвете. Ресайз помогал потому, что новая ширина роняла раскладку текста, а с ней и абзац, — и блоб строился заново.

**Что сделано.** Цвет стал частью абзаца: `create_paragraph` кладёт его в стиль текста, а раскладка помнит цвет своего абзаца. Когда текст меняет цвет, абзац строится заново — с теми же опциями, поэтому метрики текста не меняются, и Dart-сторона не перемеряет текст. Простой путь текста (`dui_draw_text`) тоже исправлен: цвет входит в ключ его абзаца, и текст другого цвета получает свой абзац.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 906 тестов. `dart test --tags native --exclude-tags clipboard` — 77 теста. Полный `dart test` — 987 тестов. Формат — без изменений. Смоуки тем Theme, Blueprint и Aqua проходят. Регрессия проверена на старой библиотеке: тест падает без правки и проходит с ней. Тест смотрит на пиксели окна: текст метки, заливку кнопки и её текст, поле ввода и его текст, метрики раскладки и простой путь текста. Полный прогон в этом окружении изредка роняет три теста, поэтому гейт идёт двумя отдельными прогонами.

**Что дальше.** Дальше — касания: в native-слое их нет вовсе, а текст, что меняет цвет каждый кадр, будет пересобирать абзац каждый кадр (п. 34 §4).

### 2026-12-08 — этап 18: жесты GTK

Жеста в duix не было: контроллеры умели слышать событие в своей фазе и водить указатель, но никто не умел узнавать форму — щелчок это или перетаскивание. В GTK это отдельный класс, `GtkGestureController`: жест следит за нажатием, узнаёт свою форму, забирает последовательность указателя и может запретить её другому жесту.

**Что сделано.** Появился `GestureController` (`lib/src/controllers/gesture.dart`) — база жеста. Жест слышит нажатие в фазе захвата, поэтому форма узнаётся раньше, чем элемент берёт нажатие себе. Нажатие принадлежит тому элементу, к которому жест прикреплён: нажатие на потомка жест не начинает, а запрещённый элемент не жестит. Жест говорит о себе одним слушателем и четырьмя фазами: `begin` (жест забрал последовательность), `update` (указатель идёт), `end` (последовательность кончилась) и `cancel` (жест не получил последовательность). `GestureGroup` — группа жестов, которые соревнуются за указатель: кто первым узнал форму, забирает последовательность, а остальные отменяются — как `GtkGesture` в GTK. Три готовых жеста: `ClickGesture` (форма узнаётся при отпускании, указатель может отойти на 4 пикселя), `DragGesture` (форма узнаётся по движению, порог 4 пикселя) и `SwipeGesture` (40 пикселей и не меньше 0.5 точки в миллисекунду — медленный drag свайпом не считается).

**Механика.** Жест не берёт указатель до распознавания формы: взял бы — заморозился бы указатель по всему дереву, и hover встал бы. Указатель берётся в момент claim, и тогда же группа отказывает остальным жестам. Отсюда известное ограничение: жест узнаёт форму, пока указатель над элементом, — если указатель ушёл раньше порога, форму узнать уже не удастся; восстановление — следующее нажатие сообщает `cancel`. Форма, узнанная при отпускании (`ClickGesture`), приходит в один момент: `begin` и `end` приходят вместе, поэтому драг в той же группе успевает победить, если указатель отошёл. Элемент, уходящий из дерева, отменяет жест.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 905 тестов. `dart test --tags native --exclude-tags clipboard` — 72 теста. Полный `dart test` — 981 тест. Формат — без изменений. Тест жестов прогнан пять раз подряд — свайп не дрожит. Смоуки тем Blueprint и Aqua проходят.

**Что дальше.** Дальше — касания: в native-слое их нет вовсе, SDL3 отдаёт их отдельными событиями, а duix их не читает.

### 2026-12-08 — этап 17: контроллер движения указателя

Указатель приходил над контролом и только над контролом: окно считало состояние «указатель сверху» для `Control` и поднимало события входа и выхода только над ними. Панель, холст, карта — всё, что рисует само, — не знали, что указатель над ними. А жест «указатель идёт» был написан руками там, где он был нужен.

**Что сделано.** Окно теперь считает путь указателя целиком: элемент под указателем и все его предки до корня дерева, а не только контролы. События `pointerEnter` и `pointerLeave` приходят каждому элементу пути, а состояние «указатель сверху» по-прежнему есть только у контрола. Появился `MotionController` (`lib/src/controllers/motion_controller.dart`) — контроллер движения указателя, как `GtkEventControllerMotion` в GTK: он говорит, когда указатель пришёл над элементом и когда ушёл, и насколько указатель прошёл. Контроллер слышит указатель над потомками элемента, поэтому контейнер знает, где указатель внутри него.

**Механика.** Контроллеру нужны две фазы: вход и выход указателя приходят к элементу одному (прямые события), а движение приходит всему пути указателя. Поэтому контроллер может называть фазу каждого события на свой вкус: `EventController.phaseOf()` отдаёт фазу события, а не только общую фазу контроллера. Пока элемент держит указатель (перетаскивание), движение приходит к нему, поэтому контроллер предка слышит и движение перетаскивания.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 895 тестов. `dart test --tags native --exclude-tags clipboard` — 72 теста. Формат — без изменений. Смоуки тем Blueprint и Aqua проходят.

**Что дальше.** Дальше — жесты: у GTK жест умеет забирать и запрещать событие, группировать жесты и считать порог начала. Это отдельная подсистема, и касаний в native-слое нет вовсе.

### 2026-12-08 — этап 16: контроллер перетаскивания

Жест перетаскивания был написан дважды, своими руками: полоса прокрутки тащила бегунок по своему счёту, а ползунок — по своему. Оба ловили нажатие, брали указатель и следили за движением, и оба должны были помнить, когда жест кончился.

**Что сделано.** Появился `DragController` (`lib/src/controllers/drag_controller.dart`) — контроллер перетаскивания, как `GtkEventControllerDrag` в GTK. Он слышит нажатие в фазе захвата, поэтому жест начинается раньше, чем элемент берёт нажатие себе. Нажатие принадлежит тому элементу, к которому контроллер прикреплён: нажатие на потомка жест не начинает, а запрещённый элемент не тащится. На время жеста контроллер берёт указатель, поэтому движение и отпускание приходят к элементу, даже если указатель ушёл из его границ. Жест говорит о себе одним слушателем: `DragPhase.begin`, `DragPhase.update`, `DragPhase.end` и `DragPhase.cancel`. Полоса прокрутки и ползунок переписаны на него: нажатие на стрелку или на дорожку полосы по-прежнему принадлежит самой полосе (она берёт нажатие в фазе захвата раньше контроллера), а бегунок тащит уже контроллер.

**Механика.** Контроллеру нужен элемент, к которому он прикреплён: он берёт указатель через него. Дерево говорит контроллеру, кто говорит (`EventController.currentHost`), а захват указателя переехал с `Control` на `UIElement`, поэтому держать указатель может любой элемент. Захват отказался от запрещённого элемента. Элемент, который уходит из дерева, отдаёт указатель, а его контроллеры узнают об этом (`EventController.onElementUnmounted`), поэтому жест отменяется, а не зависает.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 884 теста. `dart test --tags native --exclude-tags clipboard` — 72 теста. Формат — без изменений. Смоуки тем Blueprint и Aqua проходят.

**Что дальше.** Дальше — контроллер движения указателя (вход и выход указателя для любого элемента, а не только для контрола) и жесты: у GTK жест умеет забирать и запрещать событие, а у duix пока нет ничего похожего.

### 2026-12-08 — этап 15: контроллеры событий с фазами, как в GTK

События умели ходить по дереву, но подписаться на них мог только сам элемент: обработчик живёт в том же объекте, который событие и получил. В GTK это устроено иначе: `GtkEventController` живёт отдельно, прикрепляется к любому элементу и говорит, в какой фазе распространения хочет слышать событие. Без этого всякая логика «сначала посмотри, потом реагируй» и жест пишутся руками в каждом контроле.

**Что сделано.** Появились `EventController` и `EventPhase` (`lib/src/controllers/event_controller.dart`): фазы `capture`, `target` и `bubble`. Событие идёт по фазам, как в GTK: фаза захвата идёт сверху вниз, фаза цели достаётся цели, фаза всплытия идёт снизу вверх. Обработчики элемента слышат событие в той фазе, которую задаёт стратегия события, а контроллеры — в той, которую назвали сами. Свои обработчики элемента слышат событие раньше его контроллеров, как в GTK, где внутренние обработчики виджета подключены первыми. Взявший событие (`args.handled = true`) останавливает распространение. Один контроллер можно прикрепить к нескольким элементам. Контроллер окна (`Window.addController`) слышит события всего дерева и попапов и переходит на новое содержимое окна.

**Решения.** Прямые события (вход и выход указателя) не доходят до контроллеров предков и до контроллера окна: в GTK события входа и выхода не распространяются. Туннельное событие идёт только вниз по дереву и не поднимается обратно.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 875 тестов. `dart test --tags native --exclude-tags clipboard` — 72 теста. Формат — без изменений.

**Что дальше.** Дальше — готовые контроллеры и жесты: перетаскивание бегунка полосы прокрутки и ползунка написано дважды, своими руками, а касаний в native-слое нет вовсе.

### 2026-12-08 — этап 14: прямая стратегия маршрутизации и события указателя

Стратегия `direct` была объявлена в `RoutingStrategy`, но не работала: `UIElement.raiseEvent` отдавал событие всему пути от элемента к корню, как пузырь, поэтому прямые события шли так же, как всплывающие. Вход и выход указателя были только внутренним делом: окно считало состояние «указатель сверху» и меняло его, но наружу о нём никто не узнавал — подсказку или цель перетаскивания приходилось писать в обход набора.

**Что сделано.** Прямая стратегия отдаёт событие одному элементу: дерево не обходится, и остальные элементы события не видят. Набор получил события `UIElement.pointerEnter` и `UIElement.pointerLeave` — окно говорит контролу, что указатель пришёл над ним и что ушёл, когда состояние «указатель сверху» сменилось. События прямые: указатель пришёл над контролом и не над его родителем, поэтому у родителя своё событие, когда указатель приходит над ним. Указатель, который держит контрол, ведёт за собой и состояние «сверху», и события — так же, как и до этого.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 863 теста. `dart test --tags native --exclude-tags clipboard` — 72 теста. Формат — без изменений.

**Что дальше.** Дальше по этой дороге — контроллеры событий (объект, который прикрепляется к элементу и забирает событие) и жесты: перетаскивание бегунка полосы и ползунка написано дважды, своими руками, а касаний в native-слое нет вовсе.

### 2026-12-08 — этап 13: градиент фигуры не держит её в ключе кэша

Тема Aqua шла 15 кадров в секунду: её контролы красятся градиентом, а градиент бежал в координатах окна, поэтому место фигуры оставалось в ключе кэша и картинка контрола делалась заново на каждом кадре.

**Что сделано.** Картинка фигуры в кэше держит градиент рядом с фигурой: градиент сдвигается к началу фигуры, а сама фигура рисуется в начале картинки. Ключ кэша теперь лежит размером фигуры, дробной частью её места и местом градиента рядом с фигурой — а не местом фигуры. Прямая отрисовка не изменилась: градиент по-прежнему бежит в координатах окна. Правка C ABI не понадобилась: сдвиг градиента делает native-слой, у него есть и фигура, и её место.

**Замеры.** `example/native_scroll_benchmark.dart --aqua` (страница темы Aqua, окно 960×640 при масштабе 2.0, 40 строк): прокрутка на 24 пикселя — 64.7 мс на кадр, стало 16.5 мс, то есть 60 кадров в секунду вместо 15. Снимок окна темы Aqua до правки и после неё совпал пиксель в пиксель, кроме кнопки по умолчанию, что пульсирует.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 861 тест. `dart test --tags native --exclude-tags clipboard` — 72 теста, включая новый: фигура с градиентом, что переехала, держит те же пиксели. Формат — без изменений.

**Что дальше.** Кэш не помогает анимации, что меняет вид каждый кадр (пульс кнопки по умолчанию), и растеризация остаётся программной (п. 26 и п. 31 §4).

### 2026-12-08 — этап 12: живой ресайз окна красит окно один раз

Живой ресайз окна заметно тормозил: шаг ресайза стоил 47 мс, а окно рисовалось дважды на шаг. Причина оказалась не в GPU, а в том, что система присылает новый размер окна дважды — размер окна и размер его пикселей, — а оба события красили окно.

**Что сделано.** Native-слой помнит размер последнего живого ресайза окна и пропускает событие, что приносит тот же размер: окно красится один раз на шаг ресайза. Событие «окно снова видно» (expose) пропустить нельзя — система могла забрать пиксели окна, — поэтому оно красит окно всегда. Хост получил метод `SdlSkiaHost.resizeWindow`, который меняет размер окна системы по единицам содержимого окна.

**Замеры.** `example/native_resize_benchmark.dart` меняет размер окна системы по-настоящему (`SDL_SetWindowSize`) и меряет время от смены размера до кадра, что показал новый размер: шаг стоил 47 мс (среднее 47.1 мс, медиана 48.1 мс, максимум 62.4 мс) и 2.00 кадра на шаг, стало 27 мс (среднее 27.2 мс, медиана 27.3 мс, максимум 39.6 мс) и 1.00 кадра на шаг. `tool/native_benchmark.dart` меряет native-слой без набора: 40 фигур с кэшем — начало кадра 0.4 мс, растеризация 0.5 мс, вывод кадра 17.4 мс (ожидание вертикальной синхронизации); с ресайзом перед кадром — начало кадра 2.1 мс, растеризация 0.5 мс, вывод 5.0 мс.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 861 тест. `dart test --tags native --exclude-tags clipboard` — 71 тест, включая новый: окно красится один раз на ресайз (без правки тест видит две отрисовки на шаг). Формат — без изменений.

**Что дальше.** Градиент остаётся в координатах окна, поэтому место фигуры с градиентом остаётся в ключе кэша, и контрол с градиентом рисуется заново на каждом кадре (тема Aqua идёт 71 мс на кадр прокрутки). Чтобы кэш держал и его, градиент надо передавать в координатах фигуры (п. 26 и п. 31 §4).

### 2026-12-08 — этап 11: кэш растеризованного вида не зависит от места фигуры

Прокрутка и ресайз окна заметно тормозили: страница темы в стиле Blueprint шла 4 кадра в секунду. Причина оказалась не в GPU, а в кэше растеризованного вида — место фигуры входило в ключ кэша, поэтому при каждой прокрутке все тени рисовались заново, а кэш только засорялся.

**Что сделано.** Ключ кэша больше не зависит от места фигуры: тень и ореол рисуются рядом с фигурой, поэтому картинка фигуры от её места не зависит — в ключе лежит размер фигуры и дробная часть её места, от которой зависит сглаживание краёв. Градиент бежит в координатах окна, поэтому для него место остаётся в ключе. Кэш переживает пересоздание поверхности окна, поэтому ресайз больше не выбрасывает картинки. Фигура, что не влезает в бюджет кэша, рисуется сразу: картинка её больше не делается впустую. Окно получило свойство `cacheEnabled`, кэш можно выключить.

**Замеры.** `example/native_scroll_benchmark.dart` (страница темы в стиле Blueprint, окно 960×640 при масштабе 2.0, 40 строк с кнопкой намерения): прокрутка на 24 пикселя — 236 мс на кадр с кэшем и 47 мс без него, стало 17 мс, то есть 60 кадров в секунду; перерисовка всего окна — 48 мс, стало 16 мс. Тема Aqua с её градиентами: прокрутка была 411 мс на кадр, стала 71 мс. Пиксели окна темы в светлой и в тёмной теме после правки совпали с прежними.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 861 тест. `dart test --tags native --exclude-tags clipboard` — 70 тестов. Формат — без изменений.

**Что дальше.** GPU backend по-прежнему не входит в ближайшие этапы (п. 31 §4): Skia собирается без него, а цена включения — новая сборка Skia на каждой ОС, свой путь вывода в окно и запасной путь без GPU.

### 2026-12-07 — этап 10: тема в стиле Blueprint

В пакете лежит готовая тема в стиле Blueprint: `blueprintLightTheme` красит набор так, как красит Blueprint 6 — светло-серая страница, белые карточки и поля, плоские кнопки с тонкой рамкой и тенью под ними, синий основного намерения для всего, что выбрано или залито. Тема — это таблица стилей CSS, поэтому она читается как текст, а палитра темы (`BlueprintPalette`) и токен акцента (`blueprintAccentToken`) доступны программе.

**Намерения.** Намерение кнопки называет её класс: `intent-primary`, `intent-success`, `intent-warning` и `intent-danger`. Правило с предком (`button.intent-primary label`) красит текст кнопки по её намерению, поэтому текст основного намерения белый, а предупреждающего — чёрный, как в Blueprint.

**Намерение и тип.** Правило кнопки квалифицировано типом (`button.intent-primary`), поэтому класс намерения красит только кнопку и не достаёт до чужого контрола: у полосы работы с классом `intent-primary` заполненная часть синяя, а дорожка остаётся серой.

**Цвета.** Blueprint смешивает цвета через `color-mix` и `oklch`, а разборчик набора понимает только обычные цвета, поэтому смешанные цвета посчитаны и написаны как обычные: заливка кнопки покоя — `#f7f8f8`, под указателем — `#eeeff0`, нажатая — `#dfe0e2`, рамка кнопки — `rgba(69, 78, 91, 0.326)`, а заливка предупреждающего намерения — `#fbb360`.

**Слой CSS.** Таблица стилей достаёт до окна: тип `window` называет окно, и правило даёт ему фон страницы. Правило может назвать и предков цели, поэтому тема красит текст внутри кнопки. Состояние предка назвать нельзя: значения правил ложатся на контролы один раз, а состояние меняется каждый кадр.

**Отмеченное состояние.** У флажка и radio-кнопки появились свойства `boxCheckedFillColor` и `circleCheckedFillColor`: заливка отмеченного состояния отдельная от заливки покоя, поэтому отмеченный флажок синий с белой галочкой, как в Blueprint.

**Переключатель.** Тема не двигает бегунок переключателя: переключатель, который включён с самого начала, стоит на своём месте и в светлой, и в тёмной теме.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 861 тестов. `dart test --tags native --exclude-tags clipboard` — 68 тестов. `dart test --tags clipboard` — 4 теста. Смоуки `example/native_blueprint_theme.dart --smoke`, `example/native_css_theme.dart --smoke` и `example/native_aqua_theme.dart --smoke` проходят. Снимки экрана примера показывают окно темы в обеих темах: страница, карточка, кнопки всех намерений, отмеченный флажок, переключатель, radio-кнопка, ползунок, полоса работы, поле и ссылка. Окно примера — 960×640, и в него помещается вся страница.

**Тёмная тема.** `blueprintDarkTheme` красит тот же набор так, как красит Blueprint 6 в тёмном режиме: чёрная страница, тёмные карточки и поля, светло-синий фокус и ссылки, а намерения кнопок остаются своими цветами. Функция `blueprintTheme(isDark: ...)` выбирает тему по режиму, а пример переключает тему кнопкой.

**Чего нет.** Размеры контролов остаются размерами набора (п. 29 §4), а состояние предка назвать нельзя (п. 28 §4).

### 2026-12-07 — этап 9: окно помнит пиксели фигуры

Кадр больше не рисует дорогую фигуру заново: окно помнит пиксели фигуры, у которой есть градиент, тень или ореол, и кладёт их обратно на место фигуры.

**Замер.** Пример `example/native_aqua_theme.dart` на этой машине: без кэша кадр стоит около 8.5 мс растеризации — тень 3.6 мс (один вызов `SkMaskFilter::MakeBlur`) и фигуры 4.8 мс на 11 вызовов, из них пять градиентных, а градиент темы стоит около 100 нс на пиксель. С кэшем тот же кадр стоит около 0.4 мс: тень не рисуется, дорогие фигуры берутся из кэша (6 попаданий), а остальные фигуры рисуются за 220 мкс.

**Ключ.** Ключ кэша — вид фигуры, её место в окне, радиусы и все поля `DuiPaint`: цвет, обводка, прозрачность, режим наложения, тень, ореол и градиент со стопами, а также масштаб содержимого окна. Место входит в ключ, потому что градиент задан в координатах окна: сдвинутая фигура рисует другие пиксели.

**Рисование.** Фигура рисуется в отдельную поверхность с тем же масштабом и тем же дробным сдвигом, поэтому её пиксели совпадают с пикселями окна, а кладётся она в целочисленное место. Простые заливки не кэшируются: они и так дешёвые. Режим наложения, отличный от обычного, не кэшируется: такая фигура смешивает себя с пикселями под собой, и смешивание не переставляется.

**Границы.** Кэш живёт в окне: 512 записей и 4 млн пикселей, при переполнении кэш очищается, а при пересоздании поверхности и при смене масштаба окна — тоже. Фигура, что не помещается в окно, рисуется заново.

**Точность.** Кэшированная фигура и та же фигура без кэша расходятся на две единицы цвета из 255 — и только на сглаженных краях: покрытие сглаживания округляется в цвета фигуры раньше, чем цвета встретят пиксели окна. Середина фигуры и фон совпадают в точности. Расхождение не видно глазом, и оно устойчиво: кэш отдаёт одни и те же пиксели, поэтому картинка не дрожит между кадрами.

**Native ABI вырос до 10:** `dui_window_read_pixels` отдаёт пиксели окна, `dui_window_set_cache_enabled` включает и выключает кэш. Оба нужны тесту `test/native_shape_cache_test.dart`, который сверяет кэш с прямой отрисовкой.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 825 тестов. `dart test --tags native --exclude-tags clipboard` — 68 тестов. Смоуки `example/native_aqua_theme.dart --smoke` и `example/native_css_theme.dart --smoke` проходят.

**Чего нет.** Кэш не помогает анимации, что меняет вид каждый кадр: пульс кнопки по умолчанию меняет её цвет, поэтому такая фигура рисуется заново каждый тик. Фигура, что двигается, тоже: место входит в ключ кэша. Счётчиков попаданий и промахов в диагностике окна нет.

### 2026-12-07 — этап 8: слой тем в стиле CSS

Тема может держать таблицу стилей CSS: `Theme(css: CssStyleSheet.parse(text))`. Правило называет контрол по типу, по id и по классу, а значение ложится в то же свойство, что и стиль темы.

**Селектор.** Тип достаёт и сам контрол, и всех его наследников: `button` достаёт кнопку, `control` — любой контрол набора. Id достаёт один элемент: `#buyButton` — это `UIElement.styleId`. Класс достаёт группу элементов: `.danger` — это `UIElement.cssClasses`, а `addCssClass` и `removeCssClass` меняют список, и элемент берёт вид правил этого класса сразу. Правило может назвать состояние (`:hover`, `:pressed`, `:focus`, `:disabled`), и значение ложится в ветку состояния в `StateValue`: ветка состояния начинается от значения покоя, поэтому части, что назвало правило покоя, остаются.

**Вес.** Правило id сильнее правила класса, правило класса сильнее правила типа, а правила одного веса идут в порядке таблицы. Значения таблицы стилей ложатся в неявный слой, поэтому значение, что задала программа, сильнее правила.

**Свойства.** Таблица стилей пишет те же свойства, что и стили темы: `color`, `background`, `border-color`, `border-width`, `border-radius`, `font-size`, `look`, `padding`, `selection-color`, `focus-ring-color`, `focus-ring-width` и свои у каждого контрола (`box-fill-color`, `check-mark-color`, `circle-color`, `dot-color`, `track-color`, `thumb-color`). Значение вида собирается из частей: `linear-gradient` с цветами градиента, `gloss` с долей блика, `shadow` с цветом, мягкостью и сдвигом тени. Цвет — имя, шестнадцатеричный цвет из трёх, четырёх, шести или восьми знаков, либо функции `rgb` и `rgba`. Число — число или число с единицей `px`. Ошибка в таблице — `CssException`.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 825 тестов. `dart test --tags native --exclude-tags clipboard` — 64 теста. Смоук `example/native_css_theme.dart --smoke` проходит.

**Чего нет.** Окно не берёт правил таблицы стилей: фон окна остаётся свойством темы. Таблица стилей не меняет содержимое контрола и его форму — для этого шаблон. Радиальных градиентов и нескольких теней нет: вид держит один линейный градиент, одну тень и один блик. Правило с двумя состояниями запрещено: у значения свойства одна ветка на состояние.

### 2026-12-07 — этап 7: окно перерисовывает только повреждённую область

Окно больше не рисует весь кадр 60 раз в секунду: кадр перерисовывает ту часть окна, которая изменилась, а остальное хранит пиксели предыдущего кадра.

**Диагноз.** Пример `example/native_aqua_theme.dart` занимал 99.3% одного ядра (около 4% в диспетчере задач на 24 ядрах): пульсирующая кнопка по умолчанию просит кадр каждые 16 мс, а окно рисовало целиком. Кадр стоял 23.8–33.9 мс против 7.5 мс в плоской теме. Разбор кадра: очистка 0.3 мс, копирование 0.6 мс, вызовы SDL 6–8 мс (ожидание вертикальной синхронизации), растеризация Skia 15–20 мс (градиенты темы и размытия) и Dart-сторона 4.9 мс.

**Dart-часть.** Окно помнит повреждённую область: `Window.addPaintDamage` добавляет область контрола, `Window.addFullDamage` помечает всё окно, `Window.takePaintDamage` отдаёт область кадру, а `Window.frameDamage` отдаёт её элементам. `UIElement.invalidatePaint` отмечает область элемента, а `invalidateMeasure` и `invalidateArrange` — всё окно, потому что вёрстка двигает контролы. `UIElement.render` не рисует контрол, который стоит вне области: его пиксели остались от прошлого кадра. Область шире контрола на `UIElement.damageMargin` (24 пикселя) и на `UIElement.paintMargin` самого контрола — тень и ореол фокуса рисуются за границами контрола.

**Native-часть.** Native ABI вырос до 9: `dui_window_set_damage` называет область окна в пикселях. `dui_window_begin_frame` очищает фон только этой области (жёсткий клип), а рисование не клипается — иначе на границе области был бы шов. `dui_window_present` копирует в текстуру только строки области. Пустая область означает всё окно; при пересоздании поверхности окно тоже рисуется целиком.

**Кэш абзацев.** Native-слой держал один абзац на окно, поэтому два текста в кадре пересобирали абзацы каждый кадр. Теперь у каждого текста свой абзац с ключом «текст, размер шрифта, масштаб окна», а кэш ограничен 256 записями.

**Пульс.** Пульс кнопки по умолчанию идёт с 30 fps вместо 60 (`Button.pulseTickInterval`), а анимация держит свой шаг тика (`ValueAnimation.tickInterval`).

**Результат.** Процесс примера занимает 29.4% одного ядра (около 1.2% в диспетчере задач) вместо 99.3%, кадр стоит 8–9 мс вместо 23.8–33.9 мс.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 805 тестов. `dart test --tags native --exclude-tags clipboard` — 64 теста. Смоук `example/native_aqua_theme.dart --smoke` проходит.

### 2026-12-07 — этап 6, шаг 2: окно отвечает, пока набор рисует каждый кадр

Пример темы Aqua зависал после запуска. Причина была не в теме и не в рисовании, а в цикле событий: пока хост ждал события SDL, очередь сообщений копилась, и окно системы уходило в «не отвечает». Цикл событий ждёт SDL с нулевым таймаутом, когда кадр уже запланирован, поэтому очередь не копится. Проверено смоуком примера и native-тестом `test/native_event_loop_test.dart`.

### 2026-12-07 — этап 6, шаг 1: пример темы Aqua показывает всю тему

Пример `example/native_aqua_theme.dart` переписан: окно 640×560 и `DockPanel`, поэтому в окно помещается весь набор темы, а не часть его.

### 2026-12-07 — этап 6: темы Mac OS X Jaguar

Готовые темы пакета переписаны по образцу Mac OS X Jaguar: `aquaLightTheme`
рисует вид Jaguar, `aquaDarkTheme` — вид Graphite.

**Палитра Jaguar.** Светлая тема рисует окно серым `0xFFECECEC`, поля белыми,
акцент — синим `0xFF3B7DD8`; тёмная — графитовым `0xFF8E8E93` и окном
`0xFF1E1E1E`. Обе красят весь набор: кнопку с градиентом и бликом, поля, меню,
список, флажок, radio-кнопку, переключатель, ползунок, индикатор, полосу
прокрутки и рамку.

**Ореол фокуса.** Фокус — это ореол вокруг контрола: `Control.focusRingGlow`
задаёт размытие, `Control.focusRingWidth` — толщину, а форма кольца идёт от
формы контрола. Темы Jaguar включают ореол.

**Стрелки полосы.** Полоса прокрутки показывает стрелки Mac OS X в одном
конце: `ScrollBar.showsArrows`.

**Кнопка по умолчанию.** `Button.isDefault` пульсирует, а кнопка красит своим
цветом: градиент вида скрыл бы её, поэтому `ControlLook.withColor` строит
градиент от цвета кнопки.

**Radio-круг.** Radio-кнопка заливает круг: `RadioButton.circleFillColor`.

**Свойство вида у каждого контрола.** Свойство вида принадлежит самому
контролу (`Button.lookProperty` и так далее), а общий доступ даёт миксин
`ControlLookMixin<T>`: свойство базового класса нельзя писать в стиль
подкласса.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 797 тестов. `dart test --tags native --exclude-tags
clipboard` — 61 тест. Смоук `example/native_aqua_theme.dart --smoke`
проходит.

### 2026-12-07 — этап 5: пульсирующая кнопка по умолчанию

Кнопка по умолчанию в Mac OS X пульсирует, а клавиша Return берёт
её даже того, когда стоит фокус. Свое прописи теперь
без поддержки.

**Пульс.** `Button.isDefault` обовязывает кнопку по умолчанию, и она
пульсирует: цвет кнопки осветляется в средине пульса и
возвращается к цвету в конце рана. Отдельная функция
`easeInOutPulse` в `lib/src/animation.dart` идёт один подъём вверх и снижением в конец.

**Цвет кнопки.** Кнопка по умолчанию берёт свой цвет —
`Button.defaultButtonBackground` — а пульс освечляет его белым на белый цвет. У запрещённой
кнопки цвет остаётся обычным.

**Return.** Окно окна ищёт `Window.defaultButton` — первая кнопка с флажком в дереве окна.
Клавиша Return, который не сработал никем другим контролом, берёт
её.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 792 теста.

### 2026-12-07 — этап 4: поля и списки принимают вид темы

Остался три контрола, которые ещё не красят
ся своим цветом.

**Поля.** Общий ядро поля — `TextEditor` — теперь красит
ся своим цветом с видом, поэтому и `Однострочное`
поле тожно. Поле со списком берёт вид свой.

**Поле со списком.** Поле со списком — `ComboBox` — красит
ся видом своим цветом с телом поля и стрелкой.

**Меню.** Меню — `Menu` — берёт вид на своей панели. Тень
может дать панели тень под ней, как у встроки меню Mac OS X.

**Список.** Список в рамке — `ListBox` — берёт вид на своей
заливке рамки. Одино `ListView` и `TreeView` своего фона не имеют,
поэтому вид им не нужен.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 785 тестов.

### 2026-12-07 — этап 3, шаг 3: полоса прокрутки со стрелками Mac OS X

Полоса прокрутки умеет стрелки в стиле Mac OS X: оба стоят в
одном конце полосы.

**Где стоят стрелки.** Обе стрелки стоят в одном конце — внизу у
вертикальной полосы и справа у горизонтальной, как решает
Apple в `kThemeScrollBarArrowsLowerRight` (Appearance Manager Reference). В дереве справа налево полоса
зеркаливается, и стрелки стоят у левого края.

**Что делает стрелка.** Клик по стрелке листает на одну
строку (`ScrollBar.lineStep`), а удержавае стрелки листает повторно через
паузу в 400 мс и дарекой каждые 60 мс — как требует от
движения указателя, как стрелки Mac OS X.

**Геометрия.** Большой палец ходит только по дорожке, он не заходит за
стрелки: `ScrollBar.scrollTrackRect` отдаёт стрелки от дорожки, а длина большого
пальца смещается в сторону и не заходит за ней.

**Свойства.** У полосы есть `ScrollBar.showsArrows`, `ScrollBar.arrowSize`,
`ScrollBar.lineStep`, `ScrollBar.arrowColor` и `ScrollBar.thumbRadius`; большой палец берёт вид темы, а большой палец
имеет свой радиус. `ScrollViewer` задаёт своим полосам шаг
`ScrollViewer.lineScrollDistance`.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 781 тест.

### 2026-12-07 — этап 3, шаг 2: вид темы у переключателя, ползунка, индикатора и рамки

Вид темы дошёл до оставшихся контролов, у
которых есть своё тело.

**Что красит вид.** Переключатель берёт вид
на своем большом пальце, ползунок — на своём
бегунке, индикатор работы — на заполненной
части дорожки, рамка — на своей заливке. Кнопка,
флажок и radio-кнопка красят видом всё тело.

**Тень.** Тень вида заменяет тень самого контрола:
`controlBodyPaint` берёт тень из вида, если она есть, иначе —
тень контрола. Своя тень под бегунком переключателя и
ползунка остаётся, пока тема не даст свюю.

**Шарик.** Новая функция `paintControlBall` рисует круг с градиентом
вида и бликом на всём круге — так красятся бегунок
пользунка, большой палец переключателя и круг radio-кнопки.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 776 тестов.

### 2026-12-07 — этап 3, шаг 1: вид темы у контрола

Глянец и тень Jaguar нельзя раздать
по контролам: тема должна задавать
вид целиком. Для этого введён общий
механизм вида.

**Вид.** `ControlLook` (`lib/src/control_look.dart`) держит градиент
заливки, блик на верхней половине
тела и тень под ним. Свойство
`Control.lookProperty` хранит `StateValue<ControlLook>`, поэтому вид зависит
от состояния контрола, как и остальные
цвета. Геттеры `Control.look` и `Control.resolvedLook` отдают
значение и значение под текущим
состоянием.

**Правило заливки.** Если у вида есть
градиент — он заменяет цвет тела
контрола; если градиента нет —
контрол сохраняет свой цвет. Вид без
градиента, блика и тени ничего не
меняет, поэтому контрол без вида рисуется
как раньше.

**Контролы.** Вид принимают кнопка, флажок и
radio-кнопка: кнопка и флажок красят тело
градиентом и бликом, radio-кнопка заливает им свой
круг и кладёт на него блик. Вспомогательные
функции `paintControlBody`, `controlBodyPaint`, `controlGlossPaint` и `paintControlGloss`
рисуют вид в любом контроле.

**Цвет.** У `Color` появился `withAlpha`, который меняет
прозрачность цвета, не трогая его каналы.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 772 теста.

### 2026-12-07 — этап 2: ореол фокуса в стиле Mac OS X

Кольцо фокуса умеет теперь то, что делает Mac OS X: размытый ореол вокруг
контрола вместо сплошной линии внутри него.

**Формы.** У `FocusRingShape` теперь четыре формы: `rectangle`, `rounded`
(радиус берётся у контрола), `capsule` и `ellipse`. Кнопка, поле, список,
флажок и рамка берут форму и радиус свои, radio-кнопка и бегунок рисуют
круг, переключатель — капсулу. Форма из шаблона по-прежнему имеет приоритет.

**Ореол.** `Control.focusRingGlowProperty` включает ореол: размытый контур
формы стоит снаружи границ контрола и не закрывает его рисунок.
`Control.focusRingWidthProperty` задаёт толщину линии, а хук
`focusRingRadius` — радиус скругления. Ореол рисует native backend через
`Paint.glow` из этапа 1.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 763 теста.

### 2026-12-07 — примитивы рисования: градиент и ореол

Глянец и ореол фокуса в стиле Jaguar нельзя нарисовать без градиента и
размытого контура, поэтому оба примитива добавлены в рисование.

**Градиент.** `LinearGradient` (`lib/src/geometry.dart`) — отрезок от
`from` до `to` в координатах окна, список цветов и их позиции. `Paint.gradient`
заливает фигуру этим градиентом вместо её цвета; прозрачность краски
умножается на прозрачность стопов.

**Ореол.** `Glow` — цвет, размытие и толщина контура. `Paint.glow` рисует
вокруг фигуры размытую обводку до самой фигуры, а тень, как и раньше, рисует
под ней силуэт.

**Native.** C ABI вырос до версии 8: `DuiPaint` получил поля градиента (до
четырёх стопов) и ореола, а `dui_draw_rect`, `dui_draw_rounded_rect`,
`dui_draw_line` и `dui_draw_path` рисуют ореол вокруг фигуры. Градиент собран
через публичный `SkShaders::LinearGradient` — приватного `SkGradientShader` в
этой сборке Skia нет. Dart-часть и native-библиотека пересобраны.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 760 тестов. `dart test --tags native --exclude-tags
clipboard` — 61 тест, включая новый тест градиента и ореола в native.

### 2026-12-07 — слой 3, пункт 29: бокс (`Box`)

Контейнер `Box` сделан по образцу `GtkBox` из GTK 4 — первый виджет
слоя 3.

**Раскладка.** `orientation` решает, ряд это или столбец, `spacing` —
промежуток между детьми, `homogeneous` даёт всем детям одинаковый размер
по оси (максимум из их запросов). Поля бокса — это поля элемента:
`margins` пишет все четыре стороны сразу, а `marginTop`, `marginBottom`,
`marginLeft` и `marginRight` — по одной. Остаток делится поровну между
детьми с флагом `isExpanding`, а горизонтальный бокс зеркалится в дереве
с направлением right-to-left. Поперёк оси каждый ребёнок получает всю
величину бокса и сам применяет своё выравнивание — как в `StackPanel`.

**Дети.** `append`, `prepend`, `appendAfter` (с `null`-соседом — в начало,
как `gtk_box_insert_child_after`), `remove` и `reorderAfter` (как
`gtk_box_reorder_child_after`). Чужой ребёнок и чужой сосед дают
`ArgumentError`, а ребёнок, который уже принадлежит другому родителю, —
`StateError`.

**Список детей.** `ElementChildrenList` получил `insert` (через
`_prepareChild`) и `moveTo`, который переставляет ребёнка без
размонтирования — так он сохраняет фокус, каретку и прокрутку.

**Проверки.** `dart format` — без изменений, `dart analyze` — без
замечаний. `dart test --exclude-tags clipboard,native` — 759 тестов.
`dart test --tags native --exclude-tags clipboard` — 60 тестов.
`dart run example/native_box.dart --smoke` — 3 кадра, зелёный.

### 2026-12-02 — документация: библиотека, приложение, виджеты, deployment, roadmap

Документация пакета выросла с двух страниц до семи: к «как написать виджет»
и «как написать тему» добавились страницы о том, как пользоваться набором.

**Использование.** `doc/usage.md` — карта библиотеки: дерево контролов и его
базовые классы, свойства и слои их значений, состояния контрола, привязки,
маршрутизированные события и счётчик щелчков, фокус и клавиатура, цепочка
моделей предметов, сигналы предметов, семантика, шаблоны и контекст данных.

**Приложение.** `doc/app.md` — как собрано приложение: `runApp` и хост с его
собственным циклом, окно и его службы, состояние программы на
`ObservableValue`, ответ пользователю, буфер обмена и диалог файлов,
диагностика и проверка без экрана.

**Виджеты.** `doc/controls.md` — каталог набора по группам: основа дерева,
текст, кнопки и переключатели, числа, ввод текста, картинки, списки и выбор,
компоновка, окно и службы. У каждого виджета — главные свойства.

**Deployment.** `doc/deployment.md` — откуда берётся native-библиотека и в каком
порядке её ищут, сборка из исходников, бандл релиза и его проверка,
публикация, собранная программа рядом с exe, непрерывная интеграция,
платформы и пределы развёртывания.

**Roadmap.** `doc/roadmap.md` — где проект находится, что сделано по слоям,
что дальше (слои 2–5 и недостающие подсистемы), известные ограничения и
правила работы. Подробный план остался в `plan.md`.

**Проверки.** Все имена из примеров сверены с исходниками, ссылки между
страницами и из README проверены. `dart analyze` — без замечаний.
`dart test --exclude-tags clipboard,native` — 745 тестов. `dart test --tags
native --exclude-tags clipboard` — 60 тестов.

### 2026-12-02 — слой 2: сигналы по образцу GTK

Список и дерево теперь реагируют на двойной щелчок и сообщают о разных
событиях, как это делает список рабочего стола.

**Общий контракт.** Миксин `ItemSignals<T>` (`lib/src/item_signals.dart`)
держит три сигнала: `item-clicked`, `item-double-clicked` и
`item-activated`, и свойство `activateOnSingleClick`, которым выбор
переносится с двойного щелчка на одиночный. На этом контракте стоят и
список, и дерево, поэтому программа настраивает поведение одинаково у обоих.

**Счётчик щелчков.** Окно считает щелчки: `Window.doubleClickInterval`
(400 мс) и `Window.doubleClickDistance` (4 пикселя) задают, что считается
парой. Число щелчков приходит в `PointerEventArgs.clickCount`, поэтому виджет
узнаёт о паре сам и не измеряет время сам.

**Поведение.** Щелчок выбирает предмет и говорит о нём; второй щелчок пары
говорит о двойном щелчке и выбирает предмет; пара щелчков выбирает предмет
один раз — и при `activateOnSingleClick`, и без него. Маркер узла открывает
узел и не выбирает его.

**Модели.** Модель предметов (`ListModel`) отдельно сообщает о приходе и
уходе предмета, а модель фильтра (`FilterModel`) — о том, какие предметы
стали видны и какие перестали.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 745 тестов. `dart test --tags native --exclude-tags
clipboard` — 60 тестов. Смоуки `example/native_list_view.dart --smoke` и
`example/native_tree_view.dart --smoke` проходят.

### 2026-12-01 — слой 2, пункт 26: дерево (`TreeView`)

Слой 2 продолжается: четвёртым в нём сделано дерево.

**Дерево.** `TreeNode` (`lib/src/tree_node.dart`) держит значение и своих
детей и знает свой уровень. `TreeView` (`lib/src/tree_view.dart`) показывает
видимые узлы: корни и дети открытых узлов. Узел с детьми отмечен маркером —
треугольником, который смотрит вправо, пока узел закрыт, и вниз, пока
открыт.

**Клавиатура и указатель.** Дерево держит фокус: стрелки ходят по видимым
узлам, правая стрелка открывает узел или переходит к первому ребёнку, левая
закрывает узел или переходит к родителю, пробел открывает и закрывает узел,
Enter выбирает его. Щелчок по маркеру открывает узел, щелчок по строке
выбирает его.

**Что изменилось в основах.** `ItemsControl` получил `rebuildItems()`: метод
выбрасывает предметы и строит их заново, чтобы смена шаблона дошла до дерева
контрола. Дерево само является источником для модели выделения, поэтому
выбор едет за узлами, когда дерево открывается и закрывается.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 726 тестов. `dart test --tags native --exclude-tags
clipboard` — 60 тестов. Смоук `example/native_tree_view.dart --smoke`
проходит, снимок экрана примера показывает дерево с маркерами, уровнями и
выбранным узлом.

### 2026-12-01 — слой 2, пункт 25: меню, всплывающее меню и контекстное меню

Слой 2 продолжается: третьим в нём сделано меню.

**Меню.** `Menu` (`lib/src/menu.dart`) показывает пункты один под другим. Пункт
(`MenuItem`) несёт текст, текст горячей клавиши и галочку состояния, а
разделитель отделяет группы пунктов. Меню держит фокус: стрелки и клавиши
Home и End ходят по пунктам и перескакивают разделители и недоступные
пункты, Enter и пробел выбирают пункт, который стоит под указателем или
который пришёл с клавиатуры.

**Где меню показывается.** `PopupMenu` (`lib/src/popup_menu.dart`) открывает
меню в popup-слое окна: под элементом или в точке указателя. `ContextMenu`
принадлежит элементу и открывается по правой кнопке указателя. Меню
закрывается, когда пункт выбран, когда указатель щёлкнул в сторону и когда
Escape закрывает popup-слой.

**Что изменилось в основах.** Миксин `TextRendering` получил именованные
раскладки (`namedTextLayout`): пункт меню показывает два текста — надпись и
горячую клавишу, — и тексты не выбрасывают раскладку друг друга. В дереве
семантики появились роли `menu` и `menuItem` — обе в конце перечисления,
поэтому прежние роли сохранили свои номера.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 708 тестов. `dart test --tags native --exclude-tags
clipboard` — 60 тестов. Смоук `example/native_menu.dart --smoke` проходит,
снимок экрана примера показывает меню с рамкой, подсвеченным пунктом,
разделителем, галочкой и горячими клавишами.

### 2026-12-01 — слой 2, пункт 24: поле с выпадающим списком (`ComboBox`)

Слой 2 продолжается: вторым в нём сделано поле с выпадающим списком.

**Поле.** `ComboBox` (`lib/src/combo_box.dart`) показывает выбранный предмет и
открывает список предметов в popup-слое окна. Поле держит ту же цепочку
моделей, что и список: модель предметов, модель фильтра и модель выделения.
Клик, пробел и Enter открывают список, стрелки двигают выбор, клик по
предмету выбирает его и закрывает список, Escape возвращает выбор к тому, что
было выбрано до открытия. Поле держит фокус при открытом списке, поэтому
клавиатура работает с полем, а не со списком.

**Что изменилось в основах.** Popup-слой научился говорить о своём закрытии
(`PopupClosedListener`), окно отдаёт слой через `WindowHost.overlay`, а
`ItemsControl` ищет предмет под точкой в координатах окна: границы элемента
уже стоят в координатах окна, потому что раскладка передаёт их вниз по
дереву. В native backend исправлено имя клавиши Escape: код 0x1B не был в
карте имён и приходил как «27», из-за чего список по Escape не закрывался.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 687 тестов. `dart test --tags native --exclude-tags
clipboard` — 60 тестов. Смоук `example/native_combo_box.dart --smoke`
проходит, снимок экрана примера показывает поле и открытый список предметов.

### 2026-11-30 — слой 2, пункт 23: список с моделью выделения

Слой 2 начат: первым в нём сделан список.

**Цепочка моделей.** Список держит цепочку моделей, как список рабочего
стола: `ListView` → `SelectionModel` → `FilterModel` → `ListModel`. Модель
предметов (`ListModel<T>`) хранит данные и говорит об их изменениях.
Модель фильтра (`FilterModel<T>`) поверх модели прячет предметы по правилу
и переводит номер видимого предмета в номер предмета модели и обратно.
Модель выделения следит за источником: когда предметы меняются, выбранные
предметы сдвигаются на свои места, а пропавшие уходят из выделения.

**Список.** `ListView` (`lib/src/list_view.dart`) показывает предметы модели
фильтра, отмечает выбранные, берёт фокус, ходит по предметам стрелками
и клавишами Home и End, активирует выбранный предмет клавишами Space и
Enter и рисует кольцо фокуса вокруг выбранной строки. `ListBox` — тот же
список в рамке с фоном.

**Что изменилось в основах.** `ItemsControl` стал потомком `Control` (сам он
по-прежнему не берёт фокус), у него появился поиск предмета под точкой и
крючок рабочего отступа, чтобы рамка списка могла отодвинуть предметы от
своей линии.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 675 тестов. `dart test --tags native --exclude-tags
clipboard` — 60 тестов. Смоук `example/native_list_view.dart --smoke`
проходит, снимок экрана примера показывает список, поле поиска и список
в рамке.

### 2026-11-30 — слой 1, пункт 22: контейнер с заголовком (`GroupBox`)

Слой 1 закрыт: последним в нём был контейнер с заголовком.

**Контейнер.** `GroupBox` (`lib/src/group_box.dart`) — рамка вокруг
содержимого и заголовок, который стоит на её верхнем краю и разрывает
его: край рамки останавливается перед заголовком и продолжается после
него. Без заголовка рамка замкнута. Цвет заголовка и цвет рамки —
свойства со значением для каждого состояния контрола, а готовая тема
Aqua даёт рамке скруглённые углы своего стиля. У контейнера своя роль
в дереве семантики: группа, а имя узла — заголовок.

**Раскладка.** Заголовок меряется через общий миксин `TextRendering`.
Верхний край рамки стоит на середине заголовка, поэтому заголовок не
выходит за границы контрола, а содержимое лежит под ним внутри
рамки.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 641 тест. `dart test --tags native --exclude-tags
clipboard` — 60 тестов. Смоук `example/native_group_box.dart --smoke`
проходит, снимок экрана примера показывает заголовок на верхнем краю
рамки и разрыв края под ним.

### 2026-11-30 — слой 1, пункт 21: ссылка (`Hyperlink`)

В слое 1 остался один элемент: контейнер с заголовком.

**Ссылка.** `Hyperlink` (`lib/src/hyperlink.dart`) — текст, который
работает как ссылка. Он активируется кликом и клавишами Space и Enter,
под указателем берёт фокус, а подчёркивание рисует под базовой линией
текста. Цвет текста — свойство `StateValue<Color>`, поэтому готовая
тема Aqua красит ссылку своим акцентным цветом, а под указателем и под
нажатием даёт ей другой оттенок. У ссылки своя роль в дереве семантики
(`SemanticsRole.link`) и своё template-свойство.

**Общий механизм раскладки текста.** Контролы, которые рисуют свой
текст, больше не копируют разметку раскладки: миксин `TextRendering`
(`lib/src/text_rendering.dart`) знает окно, backend и направление
раскладки, отдаёт раскладку и освобождает её вместе с контролом. На
него перешли `Label` и общее ядро флажков.

**Роль в дереве семантики.** Новая роль `link` добавлена в конец
перечисления `SemanticsRole`, поэтому индексы прежних ролей не
изменились и версия native ABI осталась прежней.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 630 тестов. `dart test --tags native --exclude-tags
clipboard` — 60 тестов. Смоуки `example/native_hyperlink.dart --smoke`,
`example/native_aqua_theme.dart --smoke` и `example/native_smoke.dart
--smoke` проходят. Снимок экрана примера показывает ссылку с
подчёркиванием, ссылку без подчёркивания и запрещённую серую ссылку.

### 2026-11-30 — релиз 0.2.0

Пакет вырос до 0.2.0: дистрибуция собрана и готова к публикации на pub.dev.

**Что вошло.** Темирование в восемь шагов: состояния, токены, неявные стили и наследование тем; цвета всех контролов в каждом состоянии; форма кнопки, полей, рамки и флажка; готовые темы Aqua (светлая и тёмная); фон окна как свойство, который красит стиль темы. Окно при запуске больше не мигает: native-окно создаётся скрытым и появляется вместе с первым кадром. В пакете лежат `doc/widgets.md` и `doc/themes.md` — как написать новый виджет и как написать тему.

**Native ABI.** Версия 7: добавлена `dui_window_is_visible()`, которая отдаёт, на экране ли окно. Номер версии живёт теперь в биндингах (`NativeBindings.expectedAbiVersion`), и проверочный скрипт бандла читает его оттуда: до этого шаг Package в CI падал после смены версии.

**Сборка.** Библиотеки для macOS arm64 и Linux x64 пересобраны в CI (native job, прогон 46326942817), Windows x64 собран на этой машине. Повторный прогон 46448788401 на релизном коммите зелёный на всех трёх платформах: шаг Package больше не падает. Дистрибуция собрана `python tools/package.py --dist --version 0.2.0` в `../duix-publish`: три платформы, и рядом с библиотекой на Windows лежит ICU-файл. Каталог документации назван `doc`, а не `docs`: так требует соглашение pub о раскладке пакета.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 615 тестов. `dart test --tags native --exclude-tags clipboard` — 60 тестов. Проверка бандла: «dui_native ABI 7 loaded from the bundle, shaped width 93.4». В CI native job собрал библиотеки на трёх платформах, тесты и смоуки прошли на Windows и Linux.

### 2026-11-30 — документация: новый виджет и тема

Документация по расширению набора лежит в отдельных файлах, а не внутри README.

**Виджет.** `doc/widgets.md` описывает, из чего состоит виджет: базовые классы (`UIElement`, `Control`, `ContentControl`, `TemplatedControl`), свойства и их влияние на измерение, раскладку и рисование, состояние виджета, ввод и фокус, семантика, шаблоны и части. В конце файла — целый виджет: бейдж со счётчиком.

**Тема.** `doc/themes.md` описывает, из чего состоит тема: токены, стили, порядок стилей, слои значений, источники темы (окно, приложение, элемент дерева) и продолжение темы. В конце файла — готовая светлая и тёмная тема.

**Проверки.** Оба примера из документации проверены: код примера виджета и код примера темы проходят `dart analyze` без замечаний и выполняются. `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 615 тестов. `dart test --tags native --exclude-tags clipboard` — 60 тестов.

### 2026-11-30 — окно при запуске: мигание устранено

Окно больше не мигает при запуске: пустое окно системы с его собственным фоном и размером не появляется на экране.

**Причина.** SDL-окно создавалось сразу видимым, а первый кадр рисовался позже. Между созданием окна и первой отрисовкой пользователь видел окно системы: с его фоном и с размером, который потом менялся. Отсюда было мигание при запуске.

**Исправление.** Native-окно создаётся скрытым и показывается вместе с первым кадром: `dui_window_present` показывает окно после первой успешной отрисовки. Размер окна до первой отрисовки тоже меняется, но теперь это не видно.

**Проверка состояния.** В C ABI появилась `dui_window_is_visible()`, а в хосте — `SdlSkiaHost.isOnScreen()`, поэтому поведение проверяется тестом, а не только глазами.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 615 тестов. `dart test --tags native --exclude-tags clipboard` — 60 тестов. Смоук `example/native_aqua_theme.dart --smoke` проходит. Новый файл `test/native_window_visibility_test.dart` проверяет, что окно не видно до первого кадра и видно после него, и что хост показывает окно программы.

Native ABI версии 7, native-библиотека пересобрана.

### 2026-11-30 — этап 1 темирования, шаг 8: форма рамки и флажка

Вид набора стал цельным: тема красит теперь и рамку, и флажок, а не только кнопку и поля.

**Рамка.** У `Border` появились `cornerRadiusProperty`, `borderColorProperty` и `borderWidthProperty`. У рамки две краски: `color` — заливка, `borderColor` — цвет линии вокруг неё. Рамка рисуется скруглённым прямоугольником и обводит себя линией, если задана её толщина.

**Флажок.** У `CheckBox` появились `boxRadiusProperty` и `boxBorderWidthProperty`: радиус углов квадратика и толщина линии вокруг него. Константа `CheckBox.boxRadius` переименована в `CheckBox.defaultBoxRadius` — теперь это значение по умолчанию, а свойство `CheckBox.boxRadius` отдаёт радиус, который задала программа или тема.

**Готовые темы Aqua.** Рамка получила скругление в восемь точек и тонкую рамку, флажок — скругление в четыре с половиной точек. Снимок экрана примера показывает набор в стиле Mac OS X.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 615 тестов. `dart test --tags native --exclude-tags clipboard` — 58 тестов. Смоук `example/native_aqua_theme.dart --smoke` проходит. Новые тесты в `test/control_shape_test.dart` проверяют, что рамка рисуется скруглённой и с обводкой, что флажок рисуется скруглённым квадратиком и что темы Aqua дают им форму своего стиля.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-30 — этап 1 темирования, шаг 7: форма кнопок и полей

Тема красит теперь и форму. Кнопка и поля ввода получили радиус углов, цвет обводки и её толщину, и готовые темы Aqua дают им скруглённые углы и тонкую рамку.

**Свойства формы.** У кнопки, однострочного поля и многострочного поля появились `cornerRadiusProperty`, `borderColorProperty` и `borderWidthProperty`. Радиус и толщина — обычные числа, цвет обводки держит `StateValue<Color>`, как и остальные цвета, поэтому рамка запрещённого контрола бледнее рамки обычного. Значения по умолчанию оставляют вид прежним: углы прямые, рамки нет.

**Рисование.** Кнопка и поле рисуют фон скруглённым прямоугольником, если задан радиус, и обводят себя рамкой, если задана её толщина. Без радиуса остаётся обычный прямоугольник, поэтому вид по умолчанию не изменился.

**Готовые темы Aqua.** Обе темы дают кнопке скругление в шесть точек и полям — в пять, с тонкой рамкой: в светлой теме тёмно-серая рамка, в тёмной — светло-серая. Снимки экрана примера показывают вид Mac OS X.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 608 тестов. `dart test --tags native --exclude-tags clipboard` — 58 тестов. Смоук `example/native_aqua_theme.dart --smoke` проходит. Новый файл `test/control_shape_test.dart` проверяет, что кнопка и поля рисуются скруглёнными и с обводкой, что без радиуса они остаются прямыми, а темы Aqua дают им нужную форму.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-30 — этап 1 темирования, шаг 6: готовые темы Aqua

В пакете теперь есть готовые темы. Тема-пакет остаётся соглашением, но программе, которой нужен вид Mac OS X, больше не нужно писать тему свою.

**Две темы.** `aquaLightTheme` и `aquaDarkTheme` красят весь набор контролов в стиле Mac OS X: светлое окно и белые поля в светлой теме, тёмное окно и тёмные поля в тёмной, синий акцент для всего, что выбрано или залито. Темы независимы друг от друга: тёмная не продолжает светлую, чтобы цвет светлой темы не протёк в тёмную.

**Токен и выбор темы.** `aquaAccentToken` отдаёт акцентный цвет темы, поэтому программа красит свои акценты тем же синим. Функция `aquaTheme(isDark: ...)` отдаёт тему режима.

**Кольцо фокуса стало свойством.** Цвет кольца был зашит в код, и тема не могла его поменять. Теперь это `Control.focusRingColorProperty` с геттером `resolvedFocusRingColor`, а тема красит кольцо акцентным цветом. Значение по умолчанию — прежний синий, поэтому вид не изменился.

**Формы остаются за шаблонами.** Тема красит цвета. Скруглённые углы и рамки остаются за шаблонами контролов — это и есть выход из положения, когда темы не хватает.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 595 тестов. `dart test --tags native --exclude-tags clipboard` — 58 тестов. Смоук `example/native_aqua_theme.dart --smoke` проходит. Новый файл `test/aqua_theme_test.dart` проверяет, что обе темы красят каждый контрол своими цветами, что набор свойств у них один и тот же, что тема красит кольцо фокуса и что токен отдаёт акцент темы. Снимки экрана примера показывают светлую и тёмную темы.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-30 — этап 1 темирования, шаг 5: фон окна

Тема красит теперь и само окно. Фон окна стал свойством, а стиль темы
`Style<Window>` дотягивается до окна так же, как до любого контрола.

**Фон окна — свойство.** `Window.background` держит `StateValue<Color>`, а `Window.backgroundProperty` — его место в системе свойств. Геттер `resolvedBackground` отдаёт цвет под текущее состояние окна. Конструктор окна по-прежнему принимает простой `Color` (`Window(background: Colors.white)`), и конструктор кладёт его в `StateValue.constant`.

**Окно — владелец свойств.** `Window` теперь наследует `PropertyOwner`, а не `ObservableObject`: у окна есть свои слои значений, своя привязка и своё событие о смене значения. Стиль темы пишет в слой `implicit` окна, поэтому цвет, который задала программа, сильнее стиля темы, а тема без стиля окна снимает прежний фон.

**Тема красит окно.** `Window.theme` применяет стили темы к самому окну, как и к дереву содержимого. Тема приложения красит окно без темы его собственного. В примере `example/native_theme.dart` фон окна больше не ставится вручную: его красит тема.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 565 тестов. `dart test --tags native --exclude-tags clipboard` — 58 тестов. Смоук `example/native_theme.dart --smoke` проходит. Новый файл `test/themed_window_test.dart` проверяет, что тема красит фон окна, что цвет программы сильнее темы, что тема без стиля окна снимает прежний фон и что тема приложения достаёт до окна.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-29 — этап 1 темирования, шаг 4: `TextBox` и `TextArea`

Тема дотянута до полей ввода — последних контролов, у которых цвета были зашиты прямо в отрисовку. Теперь цвета поля, как и цвета остальных контролов, — это состояние.

**Шесть цветов поля.** У `TextBox` и `TextArea` появились свойства `colorProperty`, `backgroundProperty`, `selectionColorProperty`, `caretColorProperty`, `compositionColorProperty` и `compositionUnderlineColorProperty` с типом `StateValue<Color>`. Каждый контрол объявляет свои свойства сам, а общее ядро `TextEditor` хранит их и отдаёт геттеры `resolvedColor`, `resolvedBackground`, `resolvedSelectionColor`, `resolvedCaretColor`, `resolvedCompositionColor` и `resolvedCompositionUnderlineColor`. Цвет текста, заливка поля, выделение, каретка и набор IME берутся из этих значений, а не из констант в коде.

**Цвета по умолчанию.** Ядро редактора держит шесть значений по умолчанию (`TextEditor.defaultColor`, `defaultBackground`, `defaultSelectionColor`, `defaultCaretColor`, `defaultCompositionColor` и `defaultCompositionUnderlineColor`): чёрный текст, белый фон, голубое выделение, тёмная каретка, голубой набор IME и подчёркивание набора. Они стоят в свойствах, поэтому тема может перекрыть любое из них.

**Конструктор.** Поле по-прежнему принимает простой `Color` (`TextBox(color: Colors.black)`), и конструктор кладёт его в `StateValue.constant`. Цвет текста и остальные пять цветов задаются так же.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags clipboard,native` — 557 тестов. `dart test --tags native --exclude-tags clipboard` — 58 тестов. Смоук `example/native_theme.dart --smoke` проходит. Новый файл `test/themed_text_fields_test.dart` проверяет, что цвета темы доходят до картинки: текст и фон поля, выделение, каретка, набор IME и его подчёркивание, те же цвета у многострочного поля, а стиль одного поля не достаёт до другого.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-29 — этап 1 темирования, шаг 3: `ProgressBar`, `ScrollBar`, `Separator`, `Border`

Тема дотянута до последних контролов, у которых цвета ещё были зашиты в код
или не умели меняться по состоянию. Теперь цвет в наборе — всегда
`StateValue<Color>`, и тема красит любой контрол, кроме полей ввода.

**Заливка рамки и линия разделителя.** `Border.color` и `Separator.color`
стали `StateValue<Color>` с геттерами `resolvedColor`. Конструкторы по-прежнему
принимают простой `Color`, поэтому `Border(color: Colors.black)` и
`Separator(color: ...)` работают как раньше.

**Индикатор работы.** Константы `ProgressBar.trackColor` и
`ProgressBar.accentColor` убраны: их места заняли свойства `trackColorProperty`
и `accentColorProperty` с типом `StateValue<Color>` и геттерами
`resolvedTrackColor` и `resolvedAccentColor`. Константы запрещённых цветов
(`disabledTrackColor`, `disabledAccentColor`) остались и стоят в состоянии
`disabled` значений по умолчанию.

**Полоса прокрутки.** Цвета дорожки и бегунка были зашиты прямо в отрисовку и
не доставались до программы вообще. Теперь это свойства `trackColorProperty` и
`thumbColorProperty` с геттерами `resolvedTrackColor` и `resolvedThumbColor`.
Полосы прокрутки внутри прокручиваемой области и многострочного поля — части
своих родителей, поэтому они берут цвета темы вместе с остальной программой.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 546 тестов. `dart test --tags native --exclude-tags
clipboard` — 58 тестов. Смоук `example/native_theme.dart --smoke` проходит.
Новые тесты проверяют, что цвета темы доходят до картинки: заливка рамки,
линия разделителя, дорожка и заполненная часть индикатора, дорожка и бегунок
полосы прокрутки.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-29 — этап 1 темирования, шаг 2: `Label`, `RadioButton`, `Slider`

Тема дотянута до трёх контролов, у которых цвета либо были зашиты в код,
либо не умели меняться по состоянию.

**Цвет текста стал состоянием.** `Label.color`, `CheckBox.color`,
`Switch.color` и `RadioButton.color` теперь держат `StateValue<Color>` — тот
же тип, что и цвета кнопки, флажка и переключателя. У каждого контрола есть
геттер `resolvedColor` с цветом под текущее состояние. Общее ядро флажков
(`CheckableControl`) держит цвет текста через `StateValue<Color>`, поэтому
`CheckBox`, `Switch` и `RadioButton` делят один тип и одно поведение.
Конструктор контрола по-прежнему принимает простой `Color` и кладёт его в
`StateValue.constant`, поэтому `Label(color: Colors.black)` работает как
раньше.

**Цвета radio-кнопки.** Константы `RadioButton.circleColor` и
`RadioButton.dotColor` убраны: их места заняли свойства `circleColorProperty`
и `dotColorProperty` с типом `StateValue<Color>` и геттерами
`resolvedCircleColor` и `resolvedDotColor`. Запрещённое состояние взяло цвет
`CheckableControl.disabledColor`, как и раньше.

**Цвета ползунка.** Константы `Slider.trackColor`, `Slider.accentColor` и
`Slider.thumbColor` убраны: их места заняли свойства `trackColorProperty`,
`accentColorProperty` и `thumbColorProperty` с типом `StateValue<Color>`.
Константы запрещённых цветов (`disabledTrackColor`, `disabledAccentColor`,
`disabledThumbColor`) остались и стоят в состоянии `disabled` значений по
умолчанию.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 538 тестов. `dart test --tags native --exclude-tags
clipboard` — 58 тестов. Смоук `example/native_theme.dart --smoke` проходит.
Новый файл `test/themed_colors_test.dart` проверяет, что цвета темы доходят
до картинки: текст метки, круг и точка radio-кнопки, дорожка, заполненная
часть и бегунок ползунка.

**Значение стиля проверяется по типу.** Стиль держит сеттеры многих типов
сразу, поэтому тип значения стирается, и компилятор не ловит значение не того
типа. Теперь сеттер проверяет значение по типу свойства и говорит понятную
ошибку: «Setter for color cannot take a value of type Color». Раньше такое
значение падало внутри системы свойств сообщением о приведении типа.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-29 — этап 1 темирования: темы, состояния и неявные стили

Тема — это набор стилей и токенов, который описывает вид программы целиком.
Сделано: `StateValue<T>`, `Theme`, `ThemeToken<T>`, неявные стили, наследование
тем и визуальные свойства на состояние у первых трёх контролов.

**`StateValue<T>`** (`lib/src/state_value.dart`) — значение, которое зависит от
состояния контрола. Поля: `normal`, `hovered`, `pressed`, `focused`, `disabled`.
`resolve(WidgetState)` выбирает значение по состоянию: запрещённое состояние
важнее нажатого, нажатое важнее наведённого, наведённое важнее фокуса, а
состояние без своего значения откатывается к обычному. Есть
`StateValue.constant` для одного значения на все состояния, `withFallback`
(добирает недостающие состояния из другого значения), `copyWith`, `isEmpty`,
`isConstant` и сравнение по значению.

**`Theme` и `ThemeToken<T>`** (`lib/src/theme.dart`) — тема держит список стилей
(`List<Style<dynamic>>`), карту токенов (`Map<ThemeToken<dynamic>, Object>`) и
родительскую тему (`Theme.parent`). `allStyles` отдаёт стили родителей первыми,
поэтому стиль самой темы перекрывает стиль родителя. `token<T>()` ищет значение
в теме, а если его там нет — в родителе. Токен — константа, поэтому программа и
пакет темы, собранные отдельно, говорят об одном и том же токене: канонизация
констант даёт один и тот же объект.

**Неявные стили** — новый слой значений `implicit` в системе свойств
(`DuiValueSource.implicit`), который стоит между `inherited` и `style`:
`default < inherited < implicit < style < binding < local < animation`. Стиль
темы применяется к контролу, если контрол того же типа, что и `targetType`
стиля, и пишет значения через `DuiSetter.applyImplicitTo` в неявный слой.
Стиль самого контрола и значение, заданное программой, остаются важнее темы.
Поздний стиль перекрывает ранний. Смена темы пересобирает неявные значения:
стили, которых в новой теме нет, снимаются, и контрол возвращается к своим
значениям по умолчанию.

**Наследование тем** — `UIElement.theme` (наследуемое свойство, по образцу
`flowDirection`), `Window.theme` и `Application.theme` (тема программы
достаётся окну, у которого нет темы своей). Тема элемента перекрывает тему
родителя; присваивание `null` снимает локальную тему, и элемент снова следует
теме родителя.

**Визуальные свойства** — `Button.background`, `CheckBox.boxFillColor`,
`CheckBox.boxBorderColor`, `CheckBox.checkMarkColor`, `Switch.trackOnColor`,
`Switch.trackOffColor`, `Switch.trackBorderColor`, `Switch.thumbColor`. Каждое
свойство держит `StateValue<Color>`, а у контрола есть геттер `resolved...`,
который отдаёт цвет под текущее состояние. Зашитые в код константы
`CheckBox.boxBorderColor`, `CheckBox.boxFillColor`, `CheckBox.checkMarkColor`,
`Switch.trackOffColor`, `Switch.trackOnColor`, `Switch.trackBorderColor` и
`Switch.thumbColor` убраны: их места заняли свойства.

**Проверки.** `dart analyze` — без замечаний. `dart test --exclude-tags
clipboard,native` — 523 теста. `dart test --tags native --exclude-tags
clipboard` — 58 тестов. Смоук `example/native_theme.dart --smoke` переключает
тему по щелчку и проверяет, что новая тема дошла до кнопки и до
переключателя. Снимок экрана примера показывает тёмную тему: фон окна, кнопка,
флажок, переключатель и подписи.

Native ABI не менялся (версия 6), пересборка native не требовалась.

### 2026-11-29 — слой 1, пункт 20: векторная картинка (SVG)

Сделано:

- Добавлен разборщик SVG на Dart (`lib/src/svg.dart`), без новых
  зависимостей: он читает разметку, фигуры (`rect`, `circle`,
  `ellipse`, `line`, `polyline`, `polygon`), контуры со всеми командами
  (дуги становятся кривыми), группы, трансформации, цвета, прозрачность,
  `viewBox`, `preserveAspectRatio` и `use`.
- `parseSvg` отдаёт `SvgPicture` — картинку из фигур. Она рисуется через
  уже готовый `drawPath`, поэтому вектор остаётся резким на любом
  масштабе экрана, а native ABI не менялся.
- У картинки контрола теперь общий вид (`Picture` в `lib/src/picture.dart`):
  растр (`RasterPicture`) и вектор (`SvgPicture`) приходят к контролу
  одинаково. Источник `SvgImageSource` отдаёт разметку, а файл с
  разметкой читается как файл с картинкой — контрол смотрит на
  содержимое файла.
- `Color` сравнивается по значению: у неё появились `==` и `hashCode`,
  поэтому два цвета с одним значением — это один цвет.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 495/495;
  `dart test --tags native --exclude-tags clipboard` — 58/58.
- Новый `test/svg_test.dart` (21 тест): размер из `viewBox` и из
  `width`/`height`, фигуры, команды контура, относительные команды,
  дуги, трансформации, цвета, стиль атрибута, обводка, прозрачность
  группы, наследование заливки, `use`, отрисовка в прямоугольник,
  битая разметка и три теста контрола с векторной картинкой.
- Native-тест в `test/native_image_test.dart`: контрол рисует векторную
  картинку в настоящем окне.
- Смоук примера `example/native_image.dart --smoke` проходит: PNG и SVG
  иконки рядом, картинка из SVG-файла появляется после чтения файла.
- Снимок экрана примера показывает иконки и пять ячеек с картинками.

Дальше: слой ресурсов наподобие winforms resources или GLib resources.

### 2026-11-29 — слой 1, пункт 19 (продолжение): картинка с диска

Сделано:

- Источником картинки стал файл: `FileImageSource` отдаёт путь, окно
  читает файл, а контрол показывает картинку, когда файл прочитан.
  Контрол ждёт файл (`isLoading`) и не читает его дважды.
- У окна появился читатель файлов (`Window.fileReader`,
  `WindowHost.fileReader`), а native backend отдаёт окну
  `IoFileReader` — единственное место в проекте, которое трогает диск.
  Публичный API остаётся без `dart:io`.
- Ошибка чтения или декодирования не роняет раскладку: она попадает в
  свойство `error` контрола, и он ничего не рисует.
- Записано решение: дальше — SVG, чтобы иконки не зависели от масштаба
  экрана, потом свой слой ресурсов наподобие winforms resources или GLib
  resources. Способ разбора SVG выбирается отдельно: свой разборщик на
  Dart без новых зависимостей, готовая библиотека или native-библиотека.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 474/474;
  `dart test --tags native --exclude-tags clipboard` — 57/57.
- Пять новых тестов в `test/image_test.dart`: файл читает окно, файл
  читается снова, когда окно получает читателя, картинка декодируется
  один раз, ошибка чтения и ошибка декодирования попадают в `error`.
- Native-тест в `test/native_image_test.dart`: контрол читает настоящий
  файл `example/assets/owl.png` и показывает картинку 128×128.
- Смоук примера `example/native_image.dart --smoke` проходит: картинка
  из файла появляется после чтения файла.

Дальше: SVG, затем слой ресурсов.

### 2026-11-29 — слой 1, пункт 19: картинка и иконка (`Image`, `Icon`)

Сделано:

- Добавлен контрол `Image` (`lib/src/image.dart`): он показывает
  картинку в своём прямоугольнике. Источник — это уже готовая
  картинка (`DecodedImageSource`) или байты PNG (`PngImageSource`),
  которые декодирует backend окна через `ImageFactory`.
- Режим `ImageFit` решает, как картинка занимает прямоугольник:
  `contain` и `cover` сохраняют пропорции, `fill` растягивает,
  `none` оставляет свой размер, `scaleDown` не увеличивает маленькую
  картинку. Картинка, которая не помещается, обрезается по краям
  своего прямоугольника.
- Размер картинки в пикселях делится на масштаб окна, поэтому
  картинка сохраняет физический размер на экране любого масштаба.
- `Icon` — маленькая картинка: та же `Image` с квадратом заданного
  размера и режимом `contain`.
- Окно получило фабрику картинок (`Window.imageFactory`,
  `WindowHost.imageFactory`): native host отдаёт окну свой декодер
  при показе, поэтому картинка появляется вместе с окном. Без
  backend окно отдаёт `UnavailableImageFactory`, и декодирование
  падает с понятным сообщением.
- Низкоуровневый API картинок переехал в `lib/src/drawable_image.dart`
  (`DrawableImage`, `ImageFactory`), а `lib/src/image.dart` теперь
  описывает виджеты: так публичный слой не зависит от круга
  импортов `drawing.dart`.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 469/469;
  `dart test --tags native --exclude-tags clipboard` — 56/56.
- Новый `test/image_test.dart` (16 тестов): размер контрола равен
  размеру картинки, масштаб окна делит пиксели, режимы вписывания
  дают свои прямоугольники, обрезка по краям работает, байты PNG
  декодирует backend окна, картинка декодируется один раз, контрол
  освобождает картинку, которую декодировал сам, и не трогает
  чужую; у картинки есть имя в дереве семантики. Три теста — про
  иконку: квадрат, размер как свойство и пропорции картинки.
- Native-тест в `test/native_image_test.dart`: картинка декодируется
  в настоящем окне и занимает свой прямоугольник.
- Смоук примера `example/native_image.dart --smoke` проходит:
  backend декодирует PNG, картинка сохраняет пропорции, иконка стоит
  в квадрате.
- Снимок экрана примера показывает иконку рядом с текстом и три
  режима вписывания.

Дальше: слой 1 — остальные простые элементы.
Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-29 — слой 1, пункт 18: пустое место (`Spacer`)

Сделано:

- Добавлен `Spacer` (`lib/src/spacer.dart`): элемент, который не занимает
  места сам, но просит у контейнера остаток. Он ничего не рисует и не
  берёт фокус, поэтому в дереве семантики его нет.
- У элемента появился флаг `isExpanding` (`lib/src/ui_element.dart`): он
  говорит контейнеру, что ребёнок берёт свободное место. Элемент
  расширяется, если флаг включён, а `Spacer` включает его сразу.
- `StackPanel` делит остаток панели между расширяющимися детьми: те, что
  стоят после разделителя, уезжают к краю панели, а несколько
  разделителей делят остаток поровну. Панель без расширяющихся детей
  оставляет свободное место в конце, как и раньше, поэтому прежняя
  раскладка не изменилась.
- Свободное место делит только панель: сетка отдаёт остаток звёздочным
  дорожкам, а не детям. Это записано в §4 как долг.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 453/453;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/spacer_test.dart` (8 тестов): разделитель не занимает
  места сам, берёт остаток вертикальной и горизонтальной панели,
  разделители делят остаток поровну, панель без разделителя оставляет
  место в конце, элемент без флага не расширяется, разделитель ничего
  не рисует и не попадает в дерево семантики.
- Смоук примера `example/native_spacer.dart --smoke` проходит:
  разделитель берёт свободное место, а кнопка после него стоит у нижнего
  края окна.
- Снимок экрана примера показывает текст сверху и кнопку внизу.

Дальше: слой 1 — `Image` / `Icon` (п. 19) и остальные простые элементы.
Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-29 — слой 1, пункт 17: разделитель (`Separator`)

Сделано:

- Добавлен `Separator` (`lib/src/separator.dart`): контрол, который рисует
  тонкую линию между двумя частями раскладки. Линия идёт через `drawLine`,
  как и велит план, а её толщина и цвет — свойства контрола.
- Разделитель бывает горизонтальным и вертикальным: горизонтальная линия
  идёт по ширине контрола, вертикальная — по высоте, обе стоят
  посередине контрола поперёк своего направления. Открытая геометрия:
  `lineStart` и `lineEnd` дают концы линии.
- Разделитель почти не занимает места в раскладке: его мерка по направлению
  берёт доступное место, а поперёк — толщину линии.
- В дереве семантики появилась роль `separator`. Роль стоит в конце
  перечисления, потому что индекс роли пересекает native ABI: числа уже
  существующих ролей не изменились.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 445/445;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/separator_test.dart` (8 тестов): линия рисуется, горизонтальная
  линия идёт по ширине контрола, вертикальная — по высоте, мерка
  держит толщину, толщина и цвет берутся из свойств, смена направления и
  цвета перерисовывает линию, роль в дереве семантики, фокус не берётся.
- Смоук примера `example/native_separator.dart --smoke` проходит:
  горизонтальная линия идёт по ширине своего контрола, вертикальная — по
  высоте.
- Снимок экрана примера показывает вертикальный разделитель между двумя
  колонками и горизонтальный под ними.

Дальше: слой 1 — `Spacer` (п. 18) и остальные простые элементы ввода.
Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-29 — слой 1, пункт 16: индикатор работы (`ProgressBar`)

Сделано:

- Добавлен `ProgressBar` (`lib/src/progress_bar.dart`): контрол, который
  показывает, сколько задачи сделано. Известный режим заливает дорожку
  на долю сделанного, неопределённый режим едет сегментом по дорожке, пока
  длина задачи неизвестна.
- Доля сделанного — свойство `value` от нуля до единицы, поэтому
  двусторонняя связь держит контрол и модель равными, а значение всегда
  остаётся в диапазоне, даже если пришло из модели.
- Сегмент неопределённого режима едет на общем примитиве
  `ValueAnimation`: его проход начинается заново у конца дорожки, а
  выключение неопределённого режима останавливает анимацию. При
  размонтировании дерева таймер анимации тоже останавливается.
- Геометрия открыта: `trackRect` даёт прямоугольник дорожки,
  `filledRect` — залитую часть, `segmentRect` — едущий сегмент.
  Горизонтальная шкала заливается слева направо (справа налево в дереве
  справа налево), вертикальная — снизу вверх.
- В дереве семантики появилась роль `progressBar`, а значение ползунка
  идёт в дерево процентом. Роль стоит в конце перечисления, потому что
  индекс роли пересекает native ABI: числа уже существующих ролей не
  изменились.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 437/437;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/progress_bar_test.dart` (15 тестов): пустая шкала и заливка
  по доле, значение в диапазоне от нуля до единицы, вертикальная шкала
  снизу вверх, дерево справа налево, едущий сегмент, новый проход у конца
  дорожки, остановка анимации, известный режим без движения, двусторонняя
  связь с моделью, рисование дорожки, заливки и сегмента, серое
  состояние, семантика, фокус не берётся.
- Смоук примера `example/native_progress.dart --smoke` проходит: шкала
  заливает свою долю, сегмент едет по дорожке, двусторонняя связь
  переносит значение в модель.
- Снимок экрана примера показывает залитую шкалу и едущий сегмент
  неопределённой шкалы.

Дальше: слой 1 — `Separator` (п. 17) и остальные простые элементы ввода.
Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-29 — слой 1, пункт 15: ползунок (`Slider`)

Сделано:

- Добавлен `Slider` (`lib/src/slider.dart`): контрол, который выбирает
  число из диапазона. Контрол рисует дорожку и бегунок; бегунок тянется за
  указателем, клик по дорожке ставит его в это место, а захват бегунка
  оставляет его на месте. Клавиатура двигает значение: стрелки — на шаг,
  page-клавиши — на десять шагов, Home и End берут края диапазона.
- Значение ползунка живёт в системе свойств, поэтому двусторонняя связь
  держит контрол и модель равными. У ползунка есть диапазон (`minimum`,
  `maximum`), шаг (`step`) и направление (`orientation` — горизонтальное или
  вертикальное). Значение всегда внутри диапазона и стоит на шаге, даже
  если пришло из связанной модели или если границы диапазона сдвинулись.
- Геометрия ползунка: `thumbRect` даёт прямоугольник бегунка, `trackRect` —
  прямоугольник дорожки, `filledTrackRect` — залитую часть дорожки, а
  `ratio` — долю диапазона, на которой стоит значение. В дереве справа
  налево горизонтальный ползунок растёт влево.
- Focus ring ползунка — капсула вокруг бегунка, как у переключателя.
  В дереве семантики появилась роль `slider`, а значение ползунка идёт в
  дерево как доступное значение. Роль стоит в конце перечисления,
  потому что индекс роли пересекает native ABI: числа уже существующих
  ролей не изменились.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 422/422;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/slider_test.dart` (24 теста): положение бегунка на краях и в
  середине диапазона, drag бегунка за указателем, клик по дорожке, захват
  бегунка без скачка, значение внутри диапазона, шаг, стрелки, page-клавиши,
  Home и End, вертикальный ползунок, дерево справа налево, двусторонняя
  связь с моделью, обработчик изменения, выключенный контрол, focus ring,
  рисование дорожки, залитой части и бегунка, серое состояние, семантика,
  состояние нажатия.
- Смоук примера `example/native_slider.dart --smoke` проходит: бегунок
  едет за указателем, стрелка двигает значение, End берёт конец диапазона,
  двусторонняя связь переносит значение в модель.
- Снимок экрана примера показывает горизонтальные ползунки, залитую часть
  дорожки и вертикальный ползунок; кольцо фокуса обводит бегунок.

Дальше: слой 1 — `ProgressBar` (п. 16) и остальные простые элементы ввода.
Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-28 — слой 1, пункт 14: переключатель с анимацией

Сделано:

- Добавлен `Switch` (`lib/src/switch.dart`): контрол с двумя состояниями,
  который рисует дорожку и бегунок. Бегунок едет по дорожке при смене
  состояния, а цвет дорожки меняется вместе с ним. Состояние `isChecked`
  живёт в системе свойств, поэтому двусторонняя связь держит контрол и
  модель равными; клик и пробел переключают состояние.
- Прогресс бегунка — свойство `progress` в системе свойств: во время
  скольжения анимация держит его в слое анимации, а когда бегунок доехал,
  значение покоится в локальном слое. Контрол отдаёт и `thumbRect` —
  прямоугольник бегунка, — чтобы шаблон мог нарисовать свой бегунок.
- Добавлен общий примитив анимации `ValueAnimation`
  (`lib/src/animation.dart`): число едет от одного значения к другому по
  таймеру Dart-событий, поэтому анимация идёт и в native backend, и в
  тестах. Easing задаётся функцией (`easeOutCubic` по умолчанию),
  слушатель получает новое значение на каждом тике, а сама анимация
  владеет своим таймером и останавливается вместе с контролом.
- Общее ядро переключателей (`CheckableControl`) теперь знает ширину и
  высоту метки отдельно: `markWidth` и `markHeight` переопределяются,
  поэтому дорожка переключателя шире, чем квадрат флажка, а измерение,
  раскладка текста и focus ring считают по этим размерам.
- В дереве семантики появилась роль `toggleSwitch`. Роль стоит в конце
  перечисления, потому что индекс роли пересекает native ABI: числа уже
  существующих ролей не изменились.
- `Color.lerp` (`lib/src/geometry.dart`) смешивает два цвета — так дорожка
  переходит от серого к синему.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 398/398;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/switch_test.dart` (23 теста): клик по дорожке и по тексту,
  повторный клик, пробел, Enter не переключает, обработчик изменения,
  двусторонняя связь с моделью, выключенный контрол, измерение, положение
  дорожки и текста в обеих направлениях раскладки, положение бегунка в
  начале и в конце дорожки, скольжение бегунка туда и обратно,
  переключение без времени анимации, focus ring вокруг дорожки, рисование
  дорожки, бегунка и текста, серое состояние, семантика, состояние
  нажатия.
- Смоук примера `example/native_switch.dart --smoke` проходит: клик
  переключает переключатель, бегунок доезжает до конца дорожки, пробел
  переключает обратно, двусторонняя связь переносит состояние в модель.
- Снимок экрана примера показывает включённый, выключенный и запрещённый
  переключатели.

Дальше: слой 1 — `Slider` (п. 15) и остальные простые элементы ввода.
Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-28 — слой 1: focus ring флажка и radio-кнопки

Сделано:

- Focus ring у `CheckBox` и `RadioButton` больше не перекрывает сам виджет:
  кольцо рисуется вокруг метки (квадрата с галочкой или кружка с точкой),
  между кольцом и меткой остаётся зазор в один пиксель, а текст метки в
  кольцо не входит.
- У `RadioButton` кольцо круглое (`FocusRingShape.capsule`), у `CheckBox` —
  прямоугольное. Форма, заданная шаблоном, по-прежнему имеет приоритет.
- В каркас добавлены общие хуки `Control.focusRingBounds` (где рисуется
  кольцо) и `Control.defaultFocusRingShape` (какой формой), поэтому любой
  контрол может указать своё кольцо; база рисует кольцо по этим хукам.
- Метка переключателей отодвинута от края контрола на 3 пикселя
  (`CheckableControl.focusRingPadding`), а высота контрола резервирует
  место под кольцо, поэтому галочка и точка видны целиком.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 375/375;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новые тесты в `test/checkbox_test.dart` и `test/radio_button_test.dart`:
  кольцо стоит вокруг метки и не закрывает её, у radio-кнопки кольцо
  круглое.
- Смоуки `example/native_checkbox.dart --smoke` и
  `example/native_radio_button.dart --smoke` проходят.
- Снимки экрана показывают флажок и radio-кнопку в фокусе: кольцо обводит
  знак, зазор виден, текст метки вне кольца.

Дальше: слой 1 — `Switch` с анимацией (п. 14) и остальные простые элементы
ввода. Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-28 — слой 1, пункт 13: переключатель и группа radio

Сделано:

- Добавлен `RadioButton` (`lib/src/radio_button.dart`): кнопка группы, которая
  рисует кружок с точкой и текст метки. Значение кнопки (`value`) говорит
  группе, какой выбор кнопка означает.
- Добавлена группа `RadioGroup` (`lib/src/radio_group.dart`): контейнер с focus
  scope, который владеет выбором. Значение отмеченной кнопки живёт в свойстве
  группы (`selectedValue`), поэтому его можно связать с модельом; отмеченная
  кнопка одна, клик по отмеченной кнопке не снимает отметку, а кнопки
  вложенной группы belongят этой группе.
- Группа — focus scope: клавиатура не уходит из неё, пока Tab не выйдет из
  группы. Стрелки ходят по кнопкам группы и ведут за собой фокус: в
  вертикальной группе это вертикальные стрелки, в горизонтальной —
  горизонтальные, а в дереве справа налево стороны меняются местами.
- Общее ядро флажков вынесено в `CheckableControl`
  (`lib/src/checkable.dart`): состояние, текст метки, кегль, цвет, клавиатура,
  рисование метки и семантика. `CheckBox` и `RadioButton` делят его и рисуют
  только свою метку — квадрат с галочкой и кружок с точкой.
- В дереве семантики появилась роль `radioButton` (и роль группы `group` у
  контейнера). Роль стоит в конце перечисления, потому что индекс роли
  пересекает native ABI: числа уже существующих ролей не изменились.
- Имена CheckBox приведены к общему ядру: `boxSize` стал `markSize`,
  `boxRect` — `markRect`, `textRect` — `labelRect`. Контрол не опубликован
  ещё, поэтому ломать API не пришлось.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 373/373;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/radio_button_test.dart` (18 тестов): кнопки группы, клик по
  кнопке и по отмеченной кнопке, значение группы следует за кнопкой и ведёт
  за собой кнопку, обработчик изменения, связь с моделью, стрелки в вертикальной
  и горизонтальной группе, пробел, focus scope группы, вложенная группа,
  семантика группы и кнопок, кнопка без группы, рисование кружка и точки,
  положение кружка в дереве справа налево.
- Смоук примера `example/native_radio_button.dart --smoke` проходит: клик
  отмечает кнопку и группа отдаёт значение в модель, стрелка переносит
  выбор.
- Снимок экрана примера показывает группу с отмеченной кнопкой и отключённую
  группу.

Дальше: слой 1 — `Switch` с анимацией (п. 14) и остальные простые элементы
ввода. Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-28 — слой 1, пункт 12: флажок (`CheckBox`)

Сделано:

- Добавлен `CheckBox` (`lib/src/checkbox.dart`): контрол с двумя состояниями.
  Состояние живёт в системе свойств (`isChecked`), поэтому двусторонняя
  связь держит контрол и модель равными; клик и пробел переключают его, а
  обработчик `onChanged` сообщает о новом состоянии.
- Контрол рисует квадрат с галочкой и текст метки рядом с ним. Квадрат стоит
  у начала контрола: левый край в left-to-right, правый в right-to-left, — и
  текст метки встаёт рядом с квадратом, а не с краем окна. Выключенный
  контрол рисуется серым.
- У контрола есть свой шаблон (`template`), поэтому вид флажка можно заменить
  целиком, как у остальных контролов с собственным видом.
- В дереве семантики появилась роль `checkBox` с состоянием `checked` и
  именем из текста метки. Роль стоит в конце перечисления, потому что индекс
  роли пересекает native ABI: числа уже существующих ролей не изменились.
- Раскладка текста кэшируется в одном месте: `CachedTextLayout` в
  `lib/src/text_layout.dart`. Раньше кэш раскладки жил внутри `Label` и
  внутри `TextEditor` — две копии; теперь `Label`, `TextBox`, `TextArea` и
  `CheckBox` делят один.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 355/355;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/checkbox_test.dart` (16 тестов): клик по квадрату и по тексту
  метки, повторный клик, пробел, Enter не переключает, обработчик изменения,
  двусторонняя связь с моделью, выключенный контрол, измерение, положение
  квадрата и текста в обеих направлениях раскладки, рисование галочки и
  серого выключенного состояния, семантика, состояние нажатия.
- Смоук примера `example/native_checkbox.dart --smoke` проходит: клик
  переключает флажок, пробел переключает его обратно, двусторонняя связь
  переносит состояние в модель.
- Снимок экрана примера показывает отмеченный и неотмеченные флажки рядом с
  текстом метки.

Дальше: слой 1 — `RadioButton` с группой radio (п. 13) и остальные простые
элементы ввода. Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-28 — слой 1, пункт 20: многострочный ввод (`TextArea`)

Сделано:

- Общий каркас редактирования вынесен в `TextEditor`
  (`lib/src/text_editor.dart`): буфер, команды, composition, мышь, IME, кэш
  раскладки, попадание мыши и отрисовка. `TextBox` и `TextArea` — два
  наследника, а не две копии логики: иначе правки в одном поле расходились бы
  с другим.
- `TextArea` (`lib/src/text_area.dart`): текст переносится по словам в ширину
  поля, у поля есть вертикальная полоса прокрутки (часть
  `verticalScrollBar`), Shift+Enter вставляет перевод строки, стрелки вверх и
  вниз ходят кареткой по строкам, Home и End работают по логической строке,
  колесо мыши прокручивает текст.
- Прокрутка следует за кареткой, пока пользователь не прокрутил текст сам;
  после ручной прокрутки движение каретки снова включает следование.
- Headless-раскладка (`lib/src/headless_text_layout.dart`) переносит текст по
  словам и считает геометрию каретки, выделения и попадания мыши по визуальным
  строкам, поэтому перенос проверяется без native-бэкенда.
- Ширина раскладки при измерении совпадает с шириной, которую показывает поле:
  отступы поля и толщина полосы вычитаются из доступной ширины. До этого текст
  при измерении раскладывался по полной ширине поля, а рисовался уже в более
  узкой, поэтому перенос отличался от отрисовки.
- Каретка native-бэкенда стоит в рамке строки, а не в рамке глифа: рамка
  каретки считается по метрикам строки (`getLineMetricsAt`), поэтому высота
  каретки равна высоте строки, а вертикальная прокрутка `TextArea` попадает на
  границу строки. ABI не менялся, библиотека пересобрана.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 339/339;
  `dart test --tags native --exclude-tags clipboard` — 55/55.
- Новый `test/text_area_test.dart` (15 тестов): перенос по словам, рост поля
  вниз, Shift+Enter, клик по строке, появление и скрытие полосы, стрелки между
  строками, Home и End, колесо, ограничение прокрутки, следование за кареткой и
  ручная прокрутка, отрисовка строк, части поля.
- Новый `test/native_text_area_test.dart`: native-абзац переносит текст по
  ширине, каретка переноса стоит на своей строке, поле в native-окне переносит
  текст, Shift+Enter и переходы между строками, полоса прокрутки и следование за
  кареткой.
- Смоук примера `example/native_textarea.dart --smoke` проходит; снимок экрана
  показывает перенос по словам и вертикальную полосу прокрутки.

Дальше: слой 1 — `CheckBox` и остальные простые элементы ввода. Публикация
пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-28 — слой 0, пункт 7: направление абзаца в native backend

Сделано:

- `DuiTextLayoutOptions` получил поле `direction`: 0 — left-to-right, 1 —
  right-to-left. Native ABI версии 6, библиотека пересобрана.
- Native ставит направление абзаца через `SkParagraph::setTextDirection`, и
  направление абзаца стало базовым направлением текста: би-алгоритм
  unicode решает, где стоят прогоны строки, а сами прогоны сохраняют
  свой порядок.
- Dart передаёт направление раскладки в native: направление элемента
  доходит до абзаца, поэтому текст поля и текст метки раскладываются в
  том же направлении, в котором стоит дерево.
- Каретка, выделение и попадание мыши считаются по координатам абзаца, а
  геометрия поля (привязка текста к правому краю, смещение прокрутки от
  начала строки) осталась частью A — теперь она совпадает с настоящим
  порядком символов.
- Попадание мыши между двумя каретками surrogate pair выбирает ближайшую
  каретку, а не половину между ними: в right-to-left тексте каретки пары
  стоят в обратном порядке.
- Инструменты проверки пакета (`tool/verify_native.dart`,
  `tool/verify_published.dart`) ждут ABI версии 6.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 324/324;
  `dart test --tags native --exclude-tags clipboard` — 51/51.
- Новый `test/native_text_direction_test.dart`: в right-to-left абзаце
  первый прогон строки стоит справа, каретка первого символа иврита — на
  правом крае текста, клик по правому краю поля ставит каретку в начало
  строки, а в left-to-right поле клик по левому краю попадает в последний
  символ.
- `test/native_contract_test.dart` проверяет размер структуры опций
  раскладки в Dart (72 байта) — он совпадает с C-структурой.
- Смоуки примеров проходят: `native_smoke`, `native_textbox`,
  `native_graphics`, `native_aqua_button`, `native_template_parts`,
  `native_flow_direction`.
- Снимок экрана примера `example/native_flow_direction.dart` показывает
  иврит в поле: текст стоит у правого края и читается справа налево.

Дальше: слой 1 — простые элементы ввода, начиная с `TextArea` и
`CheckBox`. Публикация пакета 0.2.0 должна нести native ABI версии 6.

### 2026-11-28 — слой 0: направление раскладки (часть A)

Сделано:

- Добавлено направление раскладки: `FlowDirection` в `geometry.dart` и наследуемое свойство `UIElement.flowDirection`. Значение по умолчанию — left-to-right; направление наследуется по дереву, собственное значение элемента важнее наследованного, а направление окна достаётся его содержимому и overlay.
- `PropertyOwner.setLocalValue` пишет локальное значение даже когда оно равно значению по умолчанию: без этого потомок right-to-left дерева не мог оставить себе left-to-right.
- Логическое выравнивание: в `HorizontalAlignment` добавлены `start` и `end`, они разрешаются по направлению элемента. Абсолютные `left` и `right` не зеркалятся.
- Зеркалирование раскладки: горизонтальная `StackPanel` ставит первого ребёнка у правого края, `DockPanel` меняет местами `Dock.left` и `Dock.right`.
- Текст: `TextLayoutOptions` получил поле направления, `resolveTextAlignment` переводит логическое выравнивание в абсолютное для native (0 — left, 1 — center, 2 — right), поэтому ABI не менялся. Headless-раскладка теперь тоже уважает выравнивание и рисует текст по направлению.
- `TextBox` в right-to-left: текст начинается у правого края поля, горизонтальное смещение считается от начала строки, каретка остаётся видимой, попадание мыши и область ввода считаются от нового края.
- `ScrollBar` и `ScrollViewer` в right-to-left: горизонтальная полоса начинается у правого края, бегунок и клик по треку зеркалятся, вертикальная полоса вьюпорта стоит слева, содержимое начинается у правого края, колесо мыши и стрелки двигают содержимое физически.

Проверено:

- `dart analyze` — без замечаний; `dart format` применён.
- `dart test --exclude-tags clipboard,native` — 323/323; `dart test --tags native --exclude-tags clipboard` — 47/47.
- `test/flow_direction_test.dart` — 21 тест: наследование, локальное переопределение, отсоединение, окно, логическое и абсолютное выравнивание, зеркалирование панели и дока, разрешение выравнивания текста, ключ кэша опций и right-to-left поведение поля, полосы прокрутки и вьюпорта.
- Пример `example/native_flow_direction.dart` и его smoke-режим: окно с направлением right-to-left, smoke проверяет зеркалирование панели, положение вертикальной полосы и начало содержимого вьюпорта.
- Снимок экрана примера подтверждает результат: заголовок и текст поля у правого края, кнопки идут справа налево, вертикальная полоса слева, горизонтальная полоса начинается у правого края.
- Найдена и исправлена ошибка native-пути: раскладка без ограничения ширины не должна получать выравнивание, иначе абзац уезжает за правый край и каретка не находится. Теперь при бесконечной ширине выравнивание не передаётся в native, как и в headless-раскладке.

Дальше: часть B пункта 7 — направление абзаца в native backend (`SkParagraph::setTextDirection`). Это меняет структуру `DuiTextLayoutOptions`, то есть native ABI становится версии 6, и библиотеку нужно пересобрать; следующая публикация пакета (0.2.0) и так должна нести ABI 5 или 6.

### 2026-11-28 — список необходимых виджетов и подсистем

Сделано:

- Дополнен §7.1 «Список виджетов к реализации». В слое 0 добавлены
  подсистемы, которых нет в коде и без которых не собрать слои 1–5:
  направление раскладки (left-to-right и right-to-left), команды и горячие
  клавиши, стек отмены правок, форма указателя и drag & drop.
- В слое 1 добавлены `TextArea` (многострочный ввод — сейчас `TextBox`
  однострочный), `Hyperlink` и `GroupBox`; в слое 2 — `DataGrid`; в слое 3 —
  `RenderTransform`; в слое 4 — `AutoCompleteBox`; в слое 5 — `Dialog` и
  `MessageBox`, `MenuBar`, `StatusBar`, `Toast`/`Notification`.
- Пункты перенумерованы (7–51), слои и рекомендуемый порядок работ сохранены.
  У пункта про мосты accessibility убрана ссылка на прежний номер.
- В §7 «Ближайшие задачи» добавлена строка о следующей кодовой сессии.

Проверено:

- Список сверен с кодом: многострочного ввода, отмены правок, направления
  раскладки, формы указателя, команд и горячих клавиш, диалогов, меню
  приложения, таблицы, тостов и трансформаций в пакете нет — поиск по
  `lib/` и `native/src/` даёт только pointer capture, файловый диалог и
  модификатор `primaryShortcutPressed`.
- Новых пунктов нет среди уже реализованных виджетов: список «Сейчас в
  пакете» не изменился.

Дальше: следующая кодовая сессия — слой 1, начиная с `TextArea` и
`CheckBox`.

### 2026-11-28 — слой 0: шаблоны, которые не заменяют содержимое

Сделано:

- Добавлен `TemplatePart` (`lib/src/template_part.dart`): именованная часть
  контрола, которую размещает шаблон. Часть меряется, расставляется и рисуется
  через владельца (`measurePart`, `arrangePart`, `renderPart`, `hitTestPart`),
  поэтому содержимое рисует контрол, а шаблон решает только, где часть лежит.
- `TemplatedControl` получил реестр частей (`registerPart`, `part`,
  `templateParts`) и правило: часть, которую шаблон не разместил, остаётся у
  контрола — он сам её меряет, расставляет в своей области и рисует. Части
  переживают замену шаблона: перед освобождением старого дерева они
  отсоединяются от него, а без шаблона возвращаются контролу.
- `TextBox` стал `TemplatedControl` с частью `text`: текст, выделение,
  composition и caret рисует контрол, а рамку поля рисует шаблон. Геометрия
  текста (content rect, hit test, IME area) считается от границ части, а не от
  границ контрола.
- `ScrollViewer` получил своё template-свойство и три части: `content`
  (обрезанное и смещённое содержимое), `horizontalScrollBar` и
  `verticalScrollBar`. Вьюпорт в шаблоне — это границы части с содержимым,
  полосы следуют за смещением, а видимость полос считается по вьюпорту.
- Инвалидация контрола распространяется на его части: содержимое изменилось —
  части перемеряются и перерасставляются, иначе виджет видел бы устаревший
  размер содержимого.
- Смещение прокрутки обрезается по фактическому вьюпорту, а не по оценке
  фазы измерения: шаблон может мерять часть со свободным пространством, и
  оценка вьюпорта тогда неверна.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 302/302; `dart test --tags native
  --exclude-tags clipboard` — 47/47.
- `test/template_parts_test.dart` (12 тестов): часть с текстом у `TextBox`,
  текст в шаблоне и без части в шаблоне, переживание замены шаблона, возврат
  текста при снятии шаблона, освобождение части вместе с контролом, части
  `ScrollViewer`, обрезка содержимого по месту части и полосы, следующие за
  смещением.
- Смоук и снимок экрана примера `example/native_template_parts.dart`: поле в
  рамке из шаблона с текстом внутри и прокручиваемая область с полосами,
  размещёнными шаблоном.

Ограничение: части размещает только шаблон — если шаблон их не упоминает,
контрол рисует их сам, в своей области. Части нельзя пока сделать
необязательными поимённо (часть всегда рисуется, если шаблон её не скрыл).

Дальше: публикация 0.2.0 с native ABI 5.

### 2026-11-28 — слой 0, пункт 3: шаблоны для всего набора виджетов

Сделано:

- `Label` стал `TemplatedControl`: у него есть `Label.templateProperty`
  (`ControlTemplate<Label>?`), своя отрисовка переехала в
  `measureContentCore`/`renderContentCore`, а шаблон заменяет текст метки.
- `Border` и `ScrollBar` получили свои типизированные template-свойства
  (`Border.templateProperty`, `ScrollBar.templateProperty`): рамка и полоса
  прокрутки теперь темизируются.
- Исправлен перенос строки на границе бокса: раскладка Skia получает на один
  физический пиксель больше места, поэтому текст ровно по ширине бокса не
  переносит последнее слово. Раньше кнопка показывала «Продолжит», а бейдж —
  «Badg».

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 290/290; `dart test --tags native
  --exclude-tags clipboard` — 47/47.
- `test/templated_control_test.dart` (12 тестов): шаблон у метки, у рамки и у
  полосы; шаблон заменяет текст метки; текст возвращается при снятии шаблона;
  рамка показывает содержимое через `ContentPresenter`; полоса рисуется по
  шаблону.
- `test/native_text_matrix_test.dart`: текст ровно по ширине бокса остаётся на
  одной строке.
- Снимок экрана примера `native_aqua_button`: бейдж с шаблоном и карточка с
  шаблоном.

Ограничение закрыто следующей записью журнала: для `TextBox` и `ScrollViewer` сделана
модель template parts, их шаблоны не заменяют содержимое.

Дальше: слой 0 закрыт; публикация 0.2.0 с native ABI 5.

### 2026-11-28 — слой 0, пункт 1c: контуры, прозрачность, наложение и тени

Сделано:

- Добавлен `Path` (`lib/src/path.dart`): список команд контура — `moveTo`, `lineTo`,
  `quadTo`, `cubicTo`, `close`, плюс `addRect` и `addRoundedRect`; у пути есть
  границы, которые учитывают и control-точки кривых.
- `DrawingContext` получил `drawPath(path, paint)`, `RecordingDrawingContext`
  записывает `DrawPathCommand`.
- `Paint` (`lib/src/geometry.dart`) получил прозрачность (`opacity`), режим
  наложения (`blendMode`: srcOver, screen, multiply, plus, difference, lighten,
  darken, overlay) и тень (`shadow`: цвет, размытие, смещение).
- Native C ABI переведён на версию 5: paint передаётся структурой `DuiPaint`
  (цвет, обводка, прозрачность, режим наложения, тень), путь — списком команд
  `DuiPathCommand`; добавлена `dui_draw_path`, а `dui_draw_rect`,
  `dui_draw_rounded_rect`, `dui_draw_line` и `dui_draw_image` принимают paint.
- В Skia paint собирается из структуры: прозрачность умножается на альфу цвета,
  режим наложения — `SkBlendMode`, тень — силуэт фигуры с `SkMaskFilter`
  (размытие) и смещением; тень всегда заливается, даже если фигура обведена.
- Dart FFI: `DuiPaintStruct`, `DuiPathCommandStruct`, новые typedef'ы и
  `NativeBindings.drawPath`; проверка ABI поднята до 5.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 285/285; `dart test --tags native
  --exclude-tags clipboard` — 46/46 (добавлено 2 теста графики).
- Новый `test/path_test.dart` (8 тестов): команды пути, пустые пути, прямоугольник,
  скруглённый прямоугольник с обрезкой радиусов, границы с control-точками,
  свойства paint и запись пути в headless-рендерере.
- Новый `test/native_graphics_test.dart` (2 теста): путь с тенью и наложением
  рисуется в кадр, пустой путь не ломает кадр.
- `example/native_graphics.dart` — окно с кривой, карточкой с тенью и двумя
  прямоугольниками; снимок экрана подтвердил кривую, мягкую тень и оливковую
  зону наложения (multiply) с прозрачностью 0.8.

Дальше: слой 0 закрыт. Следующий этап по плану — публикация 0.2.0 с новым native
ABI (5) и пересборка бинарников для pub.dev.

### 2026-11-28 — слой 0, пункт 6b: мост Windows UI Automation

Сделано:

- Мост к UI Automation живёт в native-слое (`native/src/uia_windows.h`,
  `native/src/uia_windows.cpp`): окно перехватывает `WM_GETOBJECT` и отдаёт корень
  фрагмента (`IRawElementProviderFragmentRoot`), а тот — дерево виджетов как элементы
  `IRawElementProviderSimple`.
- Снимок дерева неизменяем и разделяется через `shared_ptr` под мьютексом: клиенты
  UI Automation зовут поставщика из своих потоков. Провайдеры узлов кэшируются в
  мосте, поэтому один и тот же элемент всегда отдаёт тот же объект.
- Свойства элемента: тип управления, имя, значение, границы на экране, `IsEnabled`,
  `IsKeyboardFocusable`, `HasKeyboardFocus`, `IsControlElement`, `IsContentElement`,
  `IsOffscreen`, `FrameworkId` (`Dui`). Текстовое поле отдаёт паттерн `Value`.
- События: перенос фокуса (`UiaRaiseAutomationEvent`) и изменение имени или значения
  (`UiaRaiseAutomationPropertyChangedEvent`) — мост сравнивает снимки соседних кадров.
- Границы считаются от начала клиентской области окна (`ClientToScreen`), поэтому
  они совпадают с координатами контролов на экране.
- Пример `example/native_accessibility.dart` (окно с `Label`, `Button` и `TextBox`) и
  скрипт `tool/verify_uia.ps1`, который читает дерево окна через UI Automation.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` и `dart test --tags native --exclude-tags
  clipboard` — без падений.
- `dart run example/native_smoke.dart --smoke` и `dart run
  example/native_textbox.dart --smoke` проходят после пересборки библиотеки.
- UIA-клиент (PowerShell + `UIAutomationClient`) видит дерево: `Window "DUI
  accessibility"` → `Custom` → `Text "Accessibility bridge"`, `Button "Press me"`,
  `Edit ""`; имена, типы управления и границы верны, у всех элементов `IsEnabled`,
  `IsControlElement` и `IsContentElement` — TRUE, фокус отмечен у кнопки.

Найденная ошибка: булевы свойства заполнялись значением `TRUE` (1), тогда как VARIANT
ждёт `VARIANT_TRUE` (-1), поэтому все состояния приходили как `False`.

Ограничение шага: мост отдаёт дерево и состояния, но не выполняет действия — `SetFocus`,
`Invoke` кнопки и запись значения поля требуют обратного вызова из native в Dart.

Дальше: слой 0, пункт 1c — `drawPath`, прозрачность и блендинг, тени.

### 2026-11-27 — слой 0, пункт 6 (мост дерева семантики)

Сделано:

- Дерево семантики окна пересекает C ABI: `dui_window_set_accessibility_tree` принимает плоский список узлов (`DuiAccessibleNode`: роль, индекс родителя, флаги состояния, границы, имя, значение), строки копируются. Ответные функции: `dui_window_get_accessibility_node_count`, `..._node_info`, `..._node_name`, `..._node_value`.
- Dart-слой публикует дерево после каждого кадра (`lib/src/native/accessibility.dart`): узлы идут в порядке обхода, у каждого — индекс родителя, состояние пакуется в битовые флаги.
- `SdlSkiaHost.nativeHandle(window)` открывает native-состояние окна (нужно для проверки моста и для будущих мостов платформ).

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 277/277; `dart test --tags native --exclude-tags clipboard` — 44/44 (было 41, добавлено 3 теста моста).
- `test/native_accessibility_test.dart`: кнопка публикуется одним узлом с ролью `button`, именем и границами; дерево из нескольких узлов хранит индексы родителей; флаги состояния следуют за контролами.

Дальше: сам мост к assistive technology — Windows UI Automation (поставщик `IRawElementProvider` поверх хранимого дерева); macOS NSAccessibility и Linux AT-SPI требуют чужих машин для проверки.

### 2026-11-27 — слой 0, пункт 2: popup-слой

Сделано:

- Добавлен `PopupLayer` (`lib/src/popup.dart`): слой, который лежит поверх содержимого окна, со своим layout и своим clip. Он мержит и раскладывает содержимое всплывающего окна, рисует его последним и перехватывает клики вне окна — содержимое под окном не реагирует на них.
- Размещение окна: `PopupPlacement` (`below`, `above`, `right`, `left`, `atPointer`, `atOwner`). Если окно не помещается снизу, оно открывается сверху.
- Окно забирает фокус на себя, `Escape` его закрывает, а фокус возвращается контролу, который окно открыл.
- `Window` получил `overlay`: слой смонтирован вместе с окном, разложен на весь размер окна, отрисован после содержимого, а hit-test окна проверяет слой раньше содержимого. Закрытый слой невидим и не участвует в hit-test.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 277/277; `dart test --tags native --exclude-tags clipboard` — 41/41.
- Новый `test/popup_test.dart` (8 тестов): размещение, переворот при нехватке места снизу, порядок отрисовки, перехват клика вне окна, клик внутри окна, Escape и возврат фокуса, закрытый слой не забирает клики.
- `example/native_smoke.dart --smoke` открывает popup в настоящем окне.

Ограничение шага: всплывающее окно живёт внутри окна, поэтому оно не может выходить за его границы. Настоящее окно ОС (отдельный popup SDL) — отдельная работа, если она понадобится.

Дальше: слой 0, пункт 6 — мосты accessibility, начнём с Windows UI Automation.

### 2026-11-27 — слой 0, пункт 5: модель выделения `SelectionModel`

Сделано:

- Добавлена `SelectionModel` (`lib/src/selection_model.dart`): одиночное и множественное выделение (`SelectionMode.single` / `SelectionMode.multiple`), выбранные индексы, текущий элемент (`selectedIndex`), якорь диапазона (`anchorIndex`), счётчик элементов (`count`).
- Операции: `select`, `toggle`, `extendTo` (диапазон от якоря), `selectAll`, `clear`, `moveSelection(delta, {extend})`, `selectFirst`, `selectLast`. Индекс вне списка отклоняется через `RangeError`.
- Модель сообщает об изменениях: `addSelectionChangedListener` получает модель, добавленные и удалённые индексы.
- Когда элементы исчезают (`count` уменьшается), выделение обрезается, а текущий элемент переходит на последний оставшийся выбранным.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 269/269; `dart test --tags native --exclude-tags clipboard` — 41/41.
- Новый `test/selection_model_test.dart` (9 тестов): одиночное и множественное выделение, уведомления, диапазон от якоря, переходы клавиатурой, расширенный переход, обрезка при уменьшении списка, выделение всего списка и очистка, отказ для индекса вне списка.

Дальше: слой 0, пункт 2 — popup-слой (всплывающие окна).

### 2026-11-27 — слой 0, пункт 4: отдельный виджет `ScrollBar`

Сделано:

- Добавлен виджет `ScrollBar` (`lib/src/scroll_bar.dart`): свой контрол с полосой и бегунком. Свойства: `orientation`, `minimum`, `maximum`, `value`, `viewportSize`, `thickness`; производные: `isScrollable`, `trackLength`, `extent`, `thumbRect`. Бегунок перетаскивается указателем, клик по полосе листает на одну страницу, значение всегда внутри диапазона. Виджет наследует `TemplatedControl`, поэтому его вид можно заменить шаблоном.
- `ScrollBarVisibility` переехал в `lib/src/scroll_bar.dart` (экспорт из `package:duix/dui.dart` не изменился).
- `ScrollViewer` переписан на двух дочерних `ScrollBar`: полосы больше не рисуются вручную, а `horizontalScrollBar` и `verticalScrollBar` доступны как публичные свойства. Просмотрщик синхронизирует с полосами диапазон, значение и размер видимой области и слушает их значения, чтобы прокрутка следовала за перетаскиванием.
- Поведение изменилось намеренно: захват указателя при перетаскивании бегунка принадлежит полосе, а не просмотрщику; hit-test полосы возвращает полосу; клик по полосе не забирает фокус (полоса не фокусируема, клавиатура принадлежит прокручиваемой области).

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 260/260; `dart test --tags native --exclude-tags clipboard` — 41/41.
- Новый `test/scroll_bar_test.dart` (7 тестов): пропорции бегунка, полоса без диапазона, перетаскивание, клик по полосе, ограничение значения, отрисовка полосы и бегунка, горизонтальная ориентация.
- `test/scroll_viewer_test.dart` и `test/native_scroll_viewer_test.dart` обновлены под новое владение указателем и hit-test; размеры бегунков и значения прокрутки не изменились.

Дальше: слой 0, пункт 5 — модель выделения `SelectionModel`.

### 2026-11-27 — слой 0, пункт 1 (часть B): растровое изображение

Сделано:

- Добавлен backend-независимый API картинок (`lib/src/image.dart`): `DrawableImage` (размер, `isDisposed`, `dispose`) и `ImageFactory` (`decodePng`). Образец взят с текстовой раскладки: ресурсы принадлежат реализации, публичный слой не знает про native.
- `DrawingContext` получил `drawImage(image, rect, paint)`; `RecordingDrawingContext` записывает `DrawImageCommand`, поэтому картинку видно в тестах без backend'а.
- Native backend (`lib/src/native/native_image.dart`): `NativeImageFactory` декодирует PNG через Skia, `NativeImage` держит native handle и освобождает его в `dispose`. `SdlSkiaHost.imageFactory` отдаёт фабрику.
- Native C ABI переведён на версию 4: `dui_image_create_from_png`, `dui_image_destroy`, `dui_image_get_size` (со структурой `DuiImageSize`) и `dui_draw_image`. PNG-сигнатура проверяется при декодировании, пиксели читаются через `SkImages::DeferredFromEncodedData`, картинка рисуется через `SkCanvas::drawImageRect` с линейной фильтрацией; нулевая ширина или высота означает натуральный размер.
- Dart FFI: `DuiImageOpaque`, `DuiImageSizeStruct`, typedef'ы и обёртки `imageCreateFromPng`/`imageGetSize`/`imageDestroy`/`drawImage` в `NativeBindings`; проверка ABI поднята до 4.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 253/253; `dart test --tags native --exclude-tags clipboard` — 41/41 (было 38, добавлено 3 теста картинок).
- `test/native_image_test.dart`: PNG 4×3 декодируется с правильным размером, мусорные байты отклоняются, картинка рисуется в кадр и показывается окном.
- `example/native_smoke.dart --smoke` проходит.

Замечание: виджет `Image`/`Icon` не входил в этот шаг — он относится к слою 1 и строится на готовой подсистеме.

Дальше: слой 0, пункт 4 — отдельный виджет `ScrollBar`; затем пункт 5 (`SelectionModel`).

### 2026-11-27 — слой 0, пункт 1 (часть A): обводка и линии

Сделано:

- `Paint` (`lib/src/geometry.dart`) получил `strokeWidth`: ноль — заливка фигуры, положительное значение — обводка контура. Добавлен `Paint.isStroke`.
- `DrawingContext` (`lib/src/drawing.dart`) получил `drawLine(from, to, paint)`. `drawRect` и `drawRoundedRect` берут ширину обводки из paint, отдельный параметр `strokeWidth` у `drawRoundedRect` убран.
- Capsule focus ring рисуется обводкой скруглённого прямоугольника, прямоугольный — четырьмя залитыми полосами (как раньше).
- `RecordingDrawingContext` записывает линии (`DrawLineCommand`), а `DrawRoundedRectCommand.strokeWidth` читается из paint.
- Native C ABI переведён на версию 3: `dui_draw_rect` принимает ширину обводки, добавлена `dui_draw_line(x1, y1, x2, y2, rgba, stroke_width)`. В Skia обводка включается через `SkPaint::kStroke_Style`, линия нулевой ширины рисуется hairline-ом.
- Dart FFI: новые typedef'ы `_DrawLineNative`/`_DrawLineDart`, `dui_draw_rect` получил седьмой аргумент, проверка ABI поднята до 3. Поправлены `tool/verify_native.dart` и `tool/verify_published.dart`.
- В примере `native_smoke` добавлены `_Rule` (линия) и `_Outline` (обводка скруглённого прямоугольника) — примитивы проверяются через настоящий native-путь.

Проверено:

- `dart analyze` — No issues found; `dart format --output=none --set-exit-if-changed lib bin example test tool` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 252/252; `dart test --tags native --exclude-tags clipboard` — 38/38 (native-библиотека пересобрана: `cmake --build native/build --config Release`).
- `example/native_smoke.dart --smoke` — линия и обводка рисуются в настоящем окне.

Замечание: изменение ABI ломает совместимость со старой native-библиотекой: Dart отказывается открывать библиотеку с другой версией ABI, поэтому библиотеку из пакета нужно пересобрать и перевыложить вместе с новой версией пакета.

Дальше: пункт 1 слоя 0 — растровое изображение (`drawImage`) с native-декодировкой PNG; после него — контуры (`drawPath`), прозрачность и тени.

### 2026-11-27 — слой 0, пункт 3: шаблоны для любого контрола

Сделано:

- Добавлен `TemplatedControl` (`lib/src/templated_control.dart`): базовый класс с механикой шаблона. Он хранит template-свойство (`DuiProperty<dynamic, ControlTemplate<dynamic>?>?`), создаёт persistent-поддерево при установке шаблона, освобождает старое при замене, отдаёт `templateRoot` и `hasTemplate`, поддерживает хук `onTemplateReplacing` и рисует focus ring сам — после контента, сверху, формой из `template?.focusRingShape`.
- `ContentControl` теперь наследует `TemplatedControl` и умеет отдавать и забирать свой контент: при замене шаблона контрол забирает контент обратно через `onTemplateReplacing`, чтобы новый шаблон показал его снова через `ContentPresenter`.
- Собственный контент виджета вынесен из `measureCore`/`arrangeCore`/`renderCore`/`hitTestCore` в `measureContentCore`/`arrangeContentCore`/`renderContentCore`/`hitTestContentCore`. База ветвится сама: при наличии шаблона она мержит, раскладывает, рисует и hit-тестит поддерево шаблона, иначе — собственный контент. Точки расширения `UIElement` для не-шаблонных виджетов (`Label`, `TextBox`, `Grid`, `StackPanel`, `DockPanel`, `ItemsControl`) не изменились.
- `Button` больше не держит собственную механику шаблона: она целиком в базе. `Button.templateProperty` (`ControlTemplate<Button>`) остался публичным и типизированным, getter `template` сужен до `ControlTemplate<Button>?` через явный downcast базового значения.
- `Border`, `ScrollViewer` и `_AquaSurface` из примера переведены на `*ContentCore`-хуки; `ScrollViewer` больше не рисует focus ring сам — это делает база.
- Экспорты: `lib/src/templated_control.dart` добавлен в `package:duix/dui.dart`.
- Добавлен `test/templated_control_test.dart` (7 тестов): шаблон на не-Button контроле, шаблон владеет measure/arrange, контент возвращается при снятии шаблона, замена шаблона освобождает старое поддерево и сохраняет контент, поддерево освобождается вместе с контролом, база рисует focus ring сама, контрол без template-свойства не поддерживает шаблоны.

Проверено:

- `dart analyze` — No issues found; `dart format --output=none --set-exit-if-changed lib bin example test tool` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 251/251 (было 244, добавлено 7).
- `dart test --tags native --exclude-tags clipboard` — 38/38.
- Смоуки: `example/native_aqua_button.dart --smoke` (шаблон, capsule focus ring, hover/pressed), `example/native_smoke.dart --smoke`, `example/native_textbox.dart --smoke`, `example/counter.dart` — проходят.

Замечание: порядок отрисовки focus ring изменился — теперь кольцо рисуется поверх контента, а не под ним. Внешний вид не-шаблонного `Button` и `ScrollViewer` не изменился, кроме порядка слоёв.

Ограничение шага: шаблон по-прежнему подписывается на отдельные typed-свойства, а не на `WidgetState` целиком — для этого нужны derived-свойства в системе свойств (отдельный шаг). Контрол без собственного template-свойства шаблон не поддерживает: `template` всегда null, установка бросает `StateError`.

Дальше: пункт 1 слоя 0 — графика: контур и обводка (`drawLine`, `drawPath`), прозрачность и блендинг, тени; затем растровое изображение с native-декодировкой PNG.

### 2026-11-27 — сборка библиотек macOS и Linux через CI

Сделано:

- Native job в CI расширен: в матрицу добавлен `macos-15` (образ `macos-14` выведен из образа GitHub — job отменялся до старта), а macOS runner делает только сборку, упаковку и выгрузку артефактов: window server у раннера нет, поэтому тесты с окнами и смоуки там пропускаются.
- Каждая native-сборка выкладывает артефакты (`actions/upload-artifact@v4`, путь `build/dist/`) — библиотеку каждой платформы можно забрать и сложить в общий релизный бандл.
- Политика `concurrency` уточнена: push отменяет предыдущий прогон (быстрый фидбек), а ручной и плановый прогоны не отменяются — иначе получаса сборка Skia прерывалась бы очередным пушем.
- Исправлен Linux- образ: SDL3 требует `libxss-dev` (XSCRNSAVER), которого не было в списке пакетов, из-за чего Linux-сборка падала на конфигурации SDL. Добавлен полный набор зависимостей SDL3 для Linux (X11, XKB, DRM, GBM, ALSA, PulseAudio, udev, EGL/GL).
- ICU-файл оказался нужен только на Windows: Skia на Unix вшивает данные ICU в библиотеку, поэтому `icudtl.dat` на Linux и macOS не существует. Убрана его проверка из `tools/bootstrap_native.py` и `native/CMakeLists.txt` (устанавливается только для Windows), а в `tools/package.py` файл стал необязательным вне Windows.
- Тест live-resize переписан так, чтобы ждать resize-событие: на Windows оно приходит внутри вызова, на Linux приходит позже, когда оконная система его доставит. Если событие не доставляется вовсе (оконного менеджера нет), тест пропускается, а не падает.
- Шаги упаковки, сборки дистрибуции и выгрузки артефактов в CI теперь выполняются всегда (`if: always()`), чтобы упавший тест не выбрасывал уже собранную библиотеку.
- Linux-библиотека весила 205 МБ: статическая линковка Skia оставляет в ней таблицу символов. Упаковщик теперь снимает символы (`strip --strip-unneeded` на Linux, `strip -x` на macOS), библиотека Windows собирается без них.
- Тест «async Dart invalidation» ждал сигнала таймера по числу итераций: на платформе без оконного менеджера ожидание события возвращается сразу, и цикл успевал завершиться раньше таймера. Теперь цикл ждёт реального времени.

Проверено:

- Первый Linux-прогон упал на конфигурации SDL3: «Couldn't find dependency package for XSCRNSAVER» — причина найдена по логу job, список зависимостей исправлен.
- macOS job отменялся, не начавшись: образ `macos-14` больше не публикуется, актуальный — `macos-15-arm64`.
- Прогон `45913881229`: Windows и macOS собраны и выгрузили артефакты (macOS-библиотека собрана с первого раза, Objective-C++-ветка диалога скомпилировалась без ошибок), Linux собрал библиотеку, но упал на одном тесте (resize-событие без оконного менеджера).
- Прогон `45916008409`: тест live-resize на Linux прошёл, но упал тест с таймером; артефакты при этом выгружены — шаги упаковки больше не блокируются упавшим тестом. Скачаны библиотеки трёх платформ: Windows 8 МБ, macOS 22 МБ, Linux 196 МБ (до снятия символов).
- Прогон `45920251125`: все job'ы зелёные, включая native на Linux. Артефакты после снятия символов: Windows 8,1 МБ, macOS 18,8 МБ, Linux 21,4 МБ.
- Политика `concurrency` в CI исправлена: имя события добавлено в группу, поэтому push больше не отменяет ручной прогон с получасовой сборкой Skia.

Готово:

- Дистрибуция собрана из артефактов CI: `windows-x64` (библиотека и `icudtl.dat`), `macos-arm64`, `linux-x64` — 61 МБ, из них сжатый архив около 25 МБ.
- Windows-библиотека из пакета проверена локально: `tool/verify_published.dart` грузит её из папки дистрибуции и measures text (ширина 93,4).
- `dart pub publish --dry-run --directory ../duix-publish` — 0 ошибок, 0 предупреждений.

Опубликовано:

- `dart pub publish -f --directory ../duix-publish` — «Successfully uploaded https://pub.dev/packages/duix version 0.1.0»; API pub.dev отдаёт `latest: 0.1.0`, дата публикации 2026-11-27T07:59:02Z. Архив 26 МБ, внутри библиотеки трёх платформ.

### 2026-11-27 — эргономичная точка входа: `runApp`

Сделано:

- Бойлерплейт из quick start (`while (host.isOpen(window)) { waitForEvent; presentWindow; await Future.delayed(Duration.zero); }` плюс `shutdown` и `dispose`) убран из публичного API: цикл событий переехал внутрь хоста.
- `NativeHost` получил метод `runWindow(window)`: показать окно, крутить цикл (доставка событий, отрисовка запланированных кадров, уступка Dart-событийному циклу) и вернуться, когда окно закрыто.
- `SdlSkiaHost.runWindow` — реализация цикла; `Application.run(window)` теперь блокирует до закрытия окна, а `Application.shutdown(window)` закрывает его.
- Добавлена функция `runApp(window)` в `package:duix/native.dart`: создаёт хост, показывает окно, крутит цикл и освобождает хост — приложение пишется в одну строку.
- Переписаны все примеры (aqua button, open file dialog, items control, scroll viewer, text gallery, textbox, smoke, frame benchmark, counter) и quick start в README.
- Добавлены тесты: `test/application_test.dart` (headless, три сценария `Application`) и `test/native_event_loop_test.dart` (native, цикл заканчивается с окном и рисует кадры).

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 229/229; `dart test --tags native --exclude-tags clipboard` — 38/38.
- Все smoke-примеры проходят: native smoke (1 кадр, presented=1), aqua button, items control (16 контейнеров), scroll viewer, text gallery, textbox; headless-пример counter печатает те же значения.
- `example/native_frame_benchmark.dart`: idle 1015,6 мс при CPU 1,54 %, 60 асинхронных обновлений, latency avg 10,4 мс, fps 62,4.

Дальше: публикация следующей версии пакета с новым API; остальные платформы (macOS x64, Linux arm64, Windows arm64) и codesign/notarization для macOS.

### 2026-11-27 — единое состояние виджета `WidgetState`

Сделано:

- Добавлен `WidgetState` (`lib/src/widget_state.dart`): одно значение с флагами `enabled`, `hovered`, `pressed`, `focused`, с `copyWith`, сравнением и `toString`. Экспортируется из `package:duix/dui.dart`.
- Базовый `Control` владеет press-состоянием: свойство `isPressedProperty` переехало из `Button` в `Control`, база подписалась на `pointerDown`/`pointerUp` и ведёт pressed-состояние сама. Виджет объявляет `handlesPointerPress` (по умолчанию false, у `Button` — true) и получает релиз через `onReleased(args)`.
- Уход указателя от контрола отменяет нажатие (`updatePointerOver(false)`), как GTK снимает active-состояние при leave-notify. Релиз вне контрола больше не активирует кнопку.
- `Control.state` собирает состояние целиком; `SemanticsState` контрола и кнопки собираются из него же — это единый источник для будущих native-мостов accessibility (UIA/NSAccessibility/AT-SPI, §7 п. 3).
- `Button` больше не ведёт pressed-состояние сам: активация переехала в `onReleased`, `focus()` остался в обработчике pointer down.
- Добавлен `test/widget_state_test.dart` (7 тестов): начальное состояние, hover, press/release, отмена нажатия при уходе указателя, disabled-контрол, фокус и связь с `SemanticsState`.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 236/236; `dart test --tags native --exclude-tags clipboard` — 38/38.
- `example/native_aqua_button.dart --smoke` проходит: шаблон по-прежнему переключает normal/hover/pressed по typed-свойствам.

Ограничение шага: `WidgetState` — производное значение, а не bindable-свойство, поэтому шаблон по-прежнему подписывается на отдельные свойства (`Control.isPressedProperty`, `Control.isPointerOverProperty`). Чтобы шаблон подписывался на состояние целиком, нужны derived-свойства в системе свойств — это отдельный шаг.

Дальше: `natural size` (minimum/natural/allocated) в layout — вторая недостающая часть модели GTK; затем native-мосты accessibility, которые публикуют `WidgetState`.

### 2026-11-27 — модель размеров GTK: minimum, natural, allocated

Сделано:

- Добавлен `SizeRequest` (`lib/src/size_request.dart`): пара `minimum` и `natural` — как `gtk_widget_get_preferred_width` в GTK. Экспортируется из `package:duix/dui.dart`.
- `UIElement.measureRequest(availableSize)` — новый примитив: по умолчанию отдаёт natural из `measureCore` и нулевой minimum, поэтому поведение существующих виджетов не меняется; виджет, которому нужен минимум, переопределяет метод.
- `UIElement.measure` считает natural и minimum отдельно (оба ограничены доступным местом), отдаёт desired = max(natural, minimum) и запоминает `_naturalSize`/`_minimumSize`.
- `UIElement.arrange` не сжимает элемент ниже минимума, если слот это позволяет; если места меньше минимума, элемент сжимается и не выходит за границы — «элемент никогда не переполняет контейнер» остаётся правилом duix.
- Новое API: `UIElement.minimumSize`, `naturalSize`, `allocatedSize` (размер, который дал родитель).
- `TextBox` переведён на модель: `_minimumWidth`/`_minimumHeight` (80×30) стали minimum-размером запроса, а не полом на natural; поведение не изменилось — и в тесте «clamps to the available width instead of overflowing it», и в остальных.
- Добавлен `test/size_request_test.dart` (8 тестов): элемент без минимума, минимум важнее меньшего natural, сжатие при нехватке места, резерв места родителем, allocated-размер, растянутый элемент, минимум TextBox, TextBox в узком окне.

Проверено:

- `dart analyze` — No issues found; `dart format` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 244/244; `dart test --tags native --exclude-tags clipboard` — 38/38.
- Примеры: native smoke (1 кадр, presented=1), TextBox smoke, headless counter, frame benchmark (idle 1005,6 мс при CPU 1,55 %, 60 обновлений, fps 63,0) — те же значения, что до шага.

Отличие от GTK: GTK считает natural размер независимо от доступного места, duix мержит в доступном месте (модель WPF). Поэтому natural в duix — «размер при текущих ограничениях», а minimum — «размер, который элемент резервирует». Следующий шаг по теме — отдельный natural размер, не зависящий от места, и производные свойства в системе свойств, чтобы шаблон подписывался на состояние и на размер целиком.

Дальше: native-мосты accessibility, которые публикуют `WidgetState` и размеры; затем отдельный natural-размер, не зависящий от места.

### 2026-11-27 — репозиторий на GitHub и публикация пакета

Сделано:

- Установлен GitHub CLI 2.106.0 (winget), выполнен вход через device flow в аккаунт `amka`; пользователь — admin организации `TenderOwl`.
- Создан публичный репозиторий `TenderOwl/duix` (описание совпадает с описанием пакета), вся история проекта запушена в ветку `main`, локальная ветка теперь отслеживает `origin/main`.
- В `pubspec.yaml` добавлены поля `homepage` и `repository` — `https://github.com/TenderOwl/duix`.
- Первый push был отклонён: OAuth-токен без scope `workflow` не позволяет создать `.github/workflows/ci.yml`. Scope добавлен через `gh auth refresh -s workflow` (повторный device flow), после чего push прошёл, и workflow `ci.yml` появился в репозитории.

Проверено:

- `dart pub publish --dry-run --directory ../duix-publish` — 0 ошибок и 0 предупреждений, сжатый архив 8 МБ, README, CHANGELOG и LICENSE внутри.
- `gh repo view TenderOwl/duix` показывает репозиторий с README пакета; `ci.yml` присутствует в репозитории.
- CI впервые запустился на GitHub и прошёл: оба пуша дали `success`, job `Dart` зелёный на `windows-latest`, `ubuntu-latest` и `macos-latest` (53–56 с). Job `Native` остался skipped — он запускается только по расписанию и вручную.

Дальше: пункт 3 «Этап 8.1, мосты accessibility». Публикацию на pub.dev можно запускать командой `dart pub publish --directory ../duix-publish` — но лучше после сборки библиотек под macOS и Linux, иначе пакет уедет с одной платформой.

### 2026-11-26 — английская документация и лицензия MIT

Сделано:

- `README.md` и `CHANGELOG.md` переведены на английский: пользовательская документация пакета должна быть на языке публикации. Внутренний рабочий документ `plan.md` остаётся на русском.
- Добавлен `LICENSE` с лицензией MIT (copyright 2026 Andrey Maksimov) — pub.dev требует файл лицензии, без него публикация не проходит.

Проверено:

- `dart pub publish --dry-run --directory ../duix-publish`: ошибок нет, пакет содержит README (4 КБ), CHANGELOG и LICENSE, сжатый архив 8 МБ. Осталась одна рекомендация — поля `homepage`/`repository` в pubspec: их нельзя заполнить без созданного remote.
- `dart analyze` — No issues found; `dart format lib bin example test` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 226/226; `dart test --tags native --exclude-tags clipboard` — 36/36.

Дальше: пункт 3 «Этап 8.1, мосты accessibility»; перед публикацией — создать remote и вписать `repository` в pubspec.

### 2026-11-26 — quick start и дистрибуция пакета

Сделано:

- Написан `README.md` с quick start для потребителей: `dart create myapp && cd myapp`, `dart pub add duix`, минимальное приложение с окном и кнопкой, порядок поиска нативной библиотеки, сборка из исходников для разработчиков пакета, таблица поддерживаемых платформ, публикация и ограничения. Добавлен `CHANGELOG.md`.
- Нативная библиотека теперь ищется **внутри установленного пакета** (`native/bin/<платформа>-<архитектура>/`). Путь пакета определяется через `Isolate.resolvePackageUri`, поэтому приложение, запущенное из исходников (`dart run`), находит библиотеку без сборки и без ручного копирования.
- `NativeBindings.openAsync()` и `NativeBindings.packageDirectory()` добавлены в API; `SdlSkiaHost.initialize()` использует async-путь. Ключ платформы считается через `Abi.current()` и совпадает с ключом, который раскладывает скрипт упаковки.
- `NativeBindings.libraryPath` показывает, откуда реально загрузилась библиотека.
- Новый исполняемый файл пакета `bin/setup_native.dart` (`dart run duix:setup_native <dir>`): копирует библиотеку и `icudtl.dat` из установленного пакета в папку приложения. Нужен для собранных приложений: скомпилированный исполняемый файл не хранит конфигурацию пакетов, и `Isolate.resolvePackageUri` в AOT возвращает null.
- `tools/package.py --dist` раскладывает собранную библиотеку в staging-каталог `build/dist/<платформа>-<архитектура>/` и собирает папку пакета `../duix-publish/` — исходники, `bin/setup_native.dart`, примеры, README, CHANGELOG, `pubspec.yaml` без `publish_to: none` и нативные библиотеки всех платформ, что нашлись в staging. Пишется `dist-manifest.json` с sha256 каждого файла и размером; недостающие платформы перечисляются предупреждением. Папка публикации лежит вне репозитория: pub прячет всё, что скрыто правилами `.gitignore` репозитория, а `build/` в ignore есть.
- Имя пакета на pub.dev проверено: `dui` уже занят чужой Flutter-библиотекой (dribbahq), свободно имя `duix` — quick start использует его.

Проверено:

- `dart analyze` — No issues found; `dart format lib bin example test` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 226/226 (плюс тесты packaging и поиска библиотеки в пакете), `dart test --tags native --exclude-tags clipboard` — 36/36.
- Сквозная проверка на «чужом» приложении с зависимостью на собранную папку дистрибуции: `dart run bin/main.dart` загрузил библиотеку изнутри пакета (`…\publish\native\bin\windows-x64\dui_native.dll`) и отрисовал 3 кадра.
- Собранное приложение: `dart compile exe bin/main.dart -o consumer.exe` + `dart run duix:setup_native .` → exe загрузил библиотеку рядом с собой и отрисовал 3 кадра.
- `python tools/package.py --dist` собрал дистрибуцию (19 125 046 байт) с библиотекой Windows x64 и ICU.
- `dart pub publish --dry-run --directory ../duix-publish` проходит по содержимому: README и CHANGELOG внутри, сжатый архив 8 МБ. Остаются ровно два пункта: файл `LICENSE` (обязателен) и поля `homepage`/`repository` в pubspec (рекомендация) — оба требуют решения владельца пакета.

Не проверено:

- Публикация на pub.dev не выполнялась: нужны аккаунт, `LICENSE` (файл ещё не выбран) и сборки библиотеки для macOS и Linux.
- Собранные приложения на macOS и Linux не проверялись: `setup_native` и порядок поиска библиотеки там не тестировались.

Дальше: пункт 3 «Этап 8.1, мосты accessibility», а также публикация пакета после выбора лицензии и сборки остальных платформ.

### 2026-11-26 — потокобезопасность native-слоя

Сделано:

- В `native/src/dui_native.cpp` введён process-wide рекурсивный мьютекс `sdl_mutex()` и класс `SdlScope`. Все экспортированные функции, работающие с SDL или с общим состоянием, берут этот мьютекс: clipboard (включая глобальную карту `clipboard_formats`), host (create/destroy/set callback/next event/wait event/wake up), window (create/destroy/size/metrics/background/text input/begin frame/clip/present), drawing (rect, rounded rect, text) и все text layout функции. Мьютекс рекурсивный, потому что live-resize event watch вызывает Dart, а тот возвращается в native.
- `SDL_Quit()` больше не вызывается: видеоподсистема живёт до конца процесса. Раньше разрушение host в одном изоляте рвал подсистему под окном другого, а повторный `SDL_Init` после `SDL_Quit` ненадёжен.
- В процессе разрешён только один native host. SDL имеет одну глобальную очередь событий, поэтому второй host забрал бы события первого; теперь второй `dui_host_create` возвращает ошибку «Only one native host per process is supported: SDL has a single global event queue…», а Dart превращает её в `StateError('Could not create SDL host: …')`.
- `SdlSkiaHost.initialize()` получил документацию этого правила: один host на процесс, host владеет любым числом окон.
- Новый `test/native_thread_safety_test.dart` (тег `native`): два изолята одновременно создают host (один выигрывает, второй получает явную ошибку, процесс не падает), host снова доступен после освобождения, два изолята одновременно шейпят текст через общий font collection.
- Попутно найден и закрыт баг гигиены native-тестов: три clipboard-теста создавали raw host, а в `finally` сначала восстанавливали clipboard и только потом уничтожали host. Когда восстановление падало («Couldn't open clipboard», буфер держит другой процесс), host не освобождался и ломал все следующие тесты. Теперь host уничтожается первым, а в тесте с публичным clipboard API dispose обёрнут во вложенный `finally`.

Проверено:

- `dart analyze` — No issues found; `dart format lib example test` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 224/224; `dart test --tags native --exclude-tags clipboard` — 36/36, три подряд запуска стабильны. Полный `dart test` — 261 проходят, падают только clipboard-тесты (environmental).
- Решающая проверка: `dart test --tags native --exclude-tags clipboard --concurrency=4` (параллельные файлы). До правки этот прогон ронял процесс с `STATUS_STACK_BUFFER_OVERRUN`; теперь процесс живёт, а конкурирующий host получает явную ошибку вместо аварии.
- Native библиотека пересобрана (`cmake --build` и полный `python tools/bootstrap_native.py`): Paragraph smoke проходит (width 124.945, height 21).
- Все native smokes проходят: smoke, textbox, items control (16 контейнеров, extent 2 400 000), scroll viewer, aqua button.
- Idle CPU не изменился: 1.55% (один прогон показал 4.63% — это шум загруженной машины, тот же процесс, что держит системный clipboard).
- Бандл пересобран под новую библиотеку: runtime-зависимости по-прежнему 11 и все системные, сквозная проверка «dui_native ABI 2 loaded from the bundle, shaped width 93.4», новый sha256 архива `b65e90e78fc82dbb096cbffc7eb8ba2f16fc3cb688ae7f45bf97b11fea86e8e7`.

Ограничение, которое остаётся осознанным: в процессе может быть только один native host. Поддержка нескольких host потребовала бы переделки глобальной очереди событий SDL на стороне Dart.

Дальше: пункт 3 «Этап 8.1, мосты accessibility» доступен на текущей машине.

### 2026-11-26 — автоматизация ScrollViewer

Сделано:

- Новый `test/native_scroll_viewer_test.dart` (тег `native`) прогоняет ScrollViewer на реальном native backend: drag вертикального ползунка, клавиатурную прокрутку и клик по треку через публичные `window.dispatchPointerDown/Move/Up` и `window.dispatchKeyDown`.
- Smoke-режим `example/native_scroll_viewer.dart` дополнен теми же проверками: drag до конца и обратно с клампингом на границах, клик по треку, клавиши `down`/`end`/`home` после `scrollViewer.focus()`.
- Найдена опасность, которую добавлял новый тестовый файл: **два файла с native-окнами, идущие в параллельных изолятах, роняют процесс** (`STATUS_STACK_BUFFER_OVERRUN`, `GetAndValidateCurrentThreadStackBounds failed`). Причина — SDL video не потокобезопасен, а `dart test` запускает файлы параллельно. Опасность не в новом тесте: она воспроизведена на двух копиях pre-existing `native_abi_test.dart` и проявляется даже без `host.dispose()` (то есть `SDL_Quit` не причина).
- `dart_test.yaml` теперь задаёт `concurrency: 1`: тестовые файлы выполняются последовательно. Раньше это держалось случайно — native-окна создавал только один файл.

Проверено:

- `dart analyze` — No issues found; `dart format lib example test` — 0 изменений.
- `dart test --exclude-tags clipboard,native` — 224/224; `dart test --tags native --exclude-tags clipboard` — 33/33, два подряд запуска стабильны.
- Полный `dart test` — 257 проходят, падают только 4 известных clipboard-теста («Couldn't open clipboard»: системный буфер удерживает другой процесс — это environmental, не регресс).
- Реальная геометрия ScrollViewer на native backend: viewport 308×200, extent 308×740, максимальный offset 540; drag на всю свободную длину трека даёт 540, дальше — клампинг в 540 и в 0; клик по треку даёт 200 (viewport), `down` → 240, `pageup` → 40, `end` → 540, `home` → 0.
- Native smokes (`native_smoke`, `native_scroll_viewer`) проходят; idle CPU не менялся.

Не проверено:

- Визуальная часть ScrollViewer (clipping, resize при разных display scales) — по-прежнему ручная проверка пользователем.
- Потокобезопасность native-слоя для приложений с несколькими изолятами не исправлена: в тестах это закрыто `concurrency: 1`, сам `dui_native` по-прежнему не сериализует SDL-вызовы (пункт 10 в §4 и пункт 12 в §7).

Дальше: пункт 3 «Этап 8.1, мосты accessibility» и пункт 12 «Потокобезопасность native-слоя» доступны на текущей машине.

### 2026-11-26 — этап 8.3, Packaging

Сделано:

- `native/CMakeLists.txt` получил install-правила: библиотека уходит в `bin/` (Windows) или `lib/` (Unix), `icudtl.dat` кладётся рядом с ней же. Путь к ICU-файлу нормализуется через `file(TO_CMAKE_PATH)`: Windows-путь с обратными слэшами CMake при установке читал как escape-последовательность и установка падала с `Invalid character escape '\U'`. Путь переопределяется через `SKIA_ICU_DATA`; если файла нет, install-правило пропускается с предупреждением, а не с ошибкой.
- rpath задан явно: `$ORIGIN` на Linux (библиотека и её приватные зависимости лежат рядом), `@executable_path;@loader_path;@executable_path/../Frameworks` и install name `@rpath` на macOS.
- Новый `tools/package.py`: ставит библиотеку через install-правила CMake, разбирает runtime-зависимости (свой PE-парсер import table на Windows, `ldd` на Linux, `otool -L` на macOS), делит их на системные и private, собирает бандл `build/release/dui_native-<version>-<platform>-<arch>/` с `manifest.json` и sha256 каждого файла и пишет воспроизводимый архив (фиксированные timestamps, отсортированные записи).
- Классификация зависимостей переписана на resolved paths: на Linux private — только библиотеки из дерева сборки проекта, на macOS private — `@rpath`-зависимости, на Windows — DLL, которых нет в System32. Прежняя версия считала private любую Linux-зависимость, не начинающуюся с `libc.so`/`libm.so`, и сломала бы упаковку на Linux (GTK, libstdc++).
- `package.py` умеет `--check-only` (только состав зависимостей) и `--skip-install` (бандл из каталога сборки). Префикс install передаётся относительным путём, чтобы в сгенерированный скрипт не попали обратные слэши.
- Новый `tool/verify_native.dart` — AOT-программа, которая грузит библиотеку из каталога рядом с exe и шейпит Unicode-текст. Это доказывает, что ICU-данные найдены рядом с библиотекой: без `icudtl.dat` раскладка не создаётся (`SkParagraph creation failed`).
- Поиск native-библиотеки в Dart начинается с каталога исполняемого файла (`Platform.resolvedExecutable`), дальше `DUI_NATIVE_LIBRARY` и абсолютный путь: упакованное приложение кладёт библиотеку рядом с exe.
- Новый `test/native_packaging_test.dart`: первый кандидат поиска — библиотека рядом с exe; тест с тегом `native` запускает `cmake --install` во временный каталог и требует, чтобы библиотека и ICU-файл лежали в одном каталоге.
- CI native job получил шаг `python tools/package.py` и `actions/setup-python`: на ubuntu-раннере нет команды `python`, а без неё и существующий `python tools/bootstrap_native.py` упал бы.

Проверено:

- `dart analyze` — No issues found; `dart format lib example test` — 0 изменений.
- `dart test` — 260/260; `dart test --exclude-tags clipboard,native` — 224/224; `dart test --tags native --exclude-tags clipboard` — 32/32.
- `cmake --install native/build --prefix build/release/install-tree` — установлены `dui_native.dll` (8 347 648 байт) и `icudtl.dat` (10 468 208 байт) в одном каталоге.
- `python tools/package.py` — 11 runtime-зависимостей, все системные; бандл и архив собраны; сквозная проверка из другого CWD: «dui_native ABI 2 loaded from the bundle, shaped width 93.4».
- Воспроизводимость: два подряд прогона дали одинаковый sha256 архива `7553dc6e1a9a450f25cc9ea8a8609d69543d6a1172e087e5f06fdc6f18f6deec`.
- Негативный контроль: без `icudtl.dat` рядом с библиотекой verify-программа падает с `SkParagraph creation failed`, то есть проверка бандла не пустая.
- Классификация зависимостей проверена синтетическими случаями для Linux, macOS и Windows.
- Native smokes (smoke, textbox) проходят; idle CPU не менялся (1.54%).

Не проверено:

- macOS и Linux: сборка, rpath в реальном приложении, universal binary, codesign. Разбор зависимостей для этих ОС написан, но на живых системах не запускался.
- Windows arm64: библиотека не собиралась.
- Запуск бандла на чистой машине без Skia/SDL/ICU не выполнялся — проверен только состав импортов DLL.

Дальше: пункт 10 «Этап 8.3, остаток — нужны другие машины» и пункт 11 «Этап 8.3, чистая машина» в §7.

### 2026-11-26 — этап 8.1, backend-independent семантика

Сделано:

- Добавлен `lib/src/semantics.dart`: `SemanticsRole`, `SemanticsState`, `SemanticsNode` и `SemanticsTree`. Узел снимает role, name, value, state, bounds и диапазон выделения текста; `SemanticsNode.element` держит ссылку на контрол, чтобы платформенный мост мог сопоставить native-объект с элементом.
- `SemanticsTree` строится по требованию: `SemanticsTree.fromElement(element)` и `Window.semanticsTree`. Фокус и выделение читаются в момент построения, поэтому снимок всегда актуален и не требует подписки на изменения.
- Элементы без роли (`SemanticsRole.none`) плоско сворачиваются — их дети поднимаются к родителю, дерево остаётся компактным. Контрол с непустым именем забирает имя своего label-контента, поэтому текст кнопки не дублируется в дереве.
- `UIElement` получил хуки `semanticsRole`, `semanticsName`, `semanticsValue`, `semanticsState` и `semanticsSelection`; `Control` по умолчанию отдаёт `focused` и `disabled`.
- Роли контролов: `Label` → label, `Button` → button (с `pressed`), `TextBox` → textBox (value, editable, выделение), `ItemsControl` → list, `ContentControl` берёт имя из контента.

Проверено:

- `dart analyze` — без замечаний; `dart format` — без изменений.
- `dart test` — 258/258; `dart test --exclude-tags clipboard,native` — 223/223; `dart test --tags native --exclude-tags clipboard` — 31/31.
- Новый `test/semantics_test.dart` (11 тестов): роли и имена зеркалят дерево UI, элементы без роли сворачиваются, фокус отражается и переносится при смене, выделение и его схлопывание видны в узле, disabled и границы совпадают с контролом, контрол забирает имя label-контента, `ItemsControl` даёт list с элементами, disposed-контрол в дерево не попадает.
- Native-смоуки (textbox, items control) проходят.

Не проверено:

- Платформенные мосты (UI Automation, NSAccessibility, AT-SPI) не реализованы — им нужен native-слой и проверка на macOS/Linux.
- Снимок семантики не проверялся в живом accessibility-инструменте (NVDA, VoiceOver, Orca) — до мостов это невозможно.

Следующий шаг:

- Windows UI Automation поверх готовой `SemanticsTree`: мост в native-слое плюс проверка на этой машине.

### 2026-11-26 — этап 8.4, CI на трёх ОС

Сделано:

- Добавлен `.github/workflows/ci.yml`. Job `dart` работает на Windows, macOS и Linux: `dart pub get`, `dart format --output=none --set-exit-if-changed lib example test`, `dart analyze`, `dart test --exclude-tags clipboard,native`. Триггеры: push в `main`, pull request, ручной запуск и еженедельное расписание.
- Job `native` собирает SDL3 и Skia из исходников через `tools/bootstrap_native.py`, затем гоняет native-тесты и smoke. Он помечен `continue-on-error`, запускается только вручную или по расписанию и работает на Windows и Ubuntu: сборка Skia требует больше диска и времени, чем даёт hosted-runner, а у macOS-runner нет window server, поэтому оконные проверки там невозможны.
- Введён тег `native` для тестов, которым нужна собранная библиотека (`native_abi_test.dart`, `native_text_matrix_test.dart`); тег объявлен в `dart_test.yaml` вместе с `clipboard`.
- Оказалось, что package:test читает аннотации уровня файла с **library directive**, а не с `main()` и не с импорта: `@Tags(['native'])` на `main()` молча не применялся, и `--tags native` не находил ни одного теста. Теги навешены на `library;`, после чего `--tags native` находит 35 тестов, а `--exclude-tags clipboard,native` — 212.

Проверено:

- `dart format --output=none --set-exit-if-changed lib example test` — код 0; `dart analyze` — без замечаний.
- `dart test --exclude-tags clipboard,native` — 212/212; `dart test --tags native --exclude-tags clipboard` — 31/31; полный `dart test` — 247/247.
- YAML workflow разобран парсером и проверен по структуре: два job, матрицы и триггеры на месте.

Не проверено:

- Сам GitHub Actions прогон выполнить отсюда нельзя: native job не проверен на раннере, включая MSVC-окружение для `clang-cl`, дисковое место под Skia и работу `xvfb-run` на Ubuntu.
- macOS native job не включён: у hosted-runner нет window server, а Skia-сборка на нём не проверена.
- Первая native-сборка в CI будет долгой — нужен прогрев кэша `.native-deps`.

Следующий шаг:

- Прогнать workflow вручную (`workflow_dispatch`) и довести native job до зелёного состояния; затем этап 8.1 semantics или этап 8.3 packaging.

### 2026-11-26 — P1, recursive dispose по дереву контролов

Сделано:

- `UIElement.dispose()` освобождает элемент и всё поддерево: отсоединяет от родителя, размонтирует, освобождает потомков, отменяет bindings и вызывает `onDisposed()`. Повторный вызов безопасен.
- `UIElement.onDisposed()` — хук для собственных ресурсов; `Label` и `TextBox` освобождают в нём native-раскладки (в том числе если контрол никогда не монтировался).
- `UIElement.removeChild(child)` — единая точка удаления ребёнка; переопределена в `Panel`, `ContentControl` и `ItemsControl`, поэтому родитель всегда знает, как убрать своего ребёнка.
- `Window.dispose()` освобождает дерево контента. `close()` контент не уничтожает — окно можно переоткрыть.
- `UIElement.isDisposed` теперь учитывает и начало dispose; дублирующий флаг в `ItemsControl` удалён, единый источник состояния — `PropertyOwner`.
- `mountTo(null)` стал идемпотентным: `onUnmounted()` больше не вызывается повторно. Монтирование disposed-элемента в окно и добавление его в панель бросают `StateError`.

Исправлено по ходу:

- `Panel.removeChild` не мог использовать `ListBase.remove` — он присваивает `null` в слот, а список элементов non-nullable; удаление идёт через `removeAt`.
- `ItemsControl.dispose()` освобождал контейнеры, но не их элементы: элементы теперь dispose-ятся до удаления контейнеров.

Проверено:

- `dart analyze` — без замечаний; `dart format` — без изменений.
- `dart test` — 247/247; `dart test --exclude-tags clipboard` — 243/243.
- Новый `test/dispose_test.dart` (12 тестов): освобождение native-раскладок поддерева, отсоединение от родителя, dispose всех потомков, идемпотентность, снятие фокуса, запрет вернуть disposed-элемент в дерево, запрет мутаций, `Window.dispose()`, сохранение контента при `close()`, отсоединение контента `ContentControl`, освобождение контейнеров `ItemsControl`.
- Native-смоуки (smoke, textbox, aqua button, items control) проходят.

Не проверено:

- macOS/Linux не затрагивались.
- Ручная проверка lifecycle (dispose поддерева в живом окне, переоткрытие окна после `close()`) не проводилась.

Следующий шаг:

- Этап 8.4 CI: `.github/workflows` с analyze/test и native build на трёх ОС; затем этап 8.1 semantics.

### 2026-11-26 — P1, legacy `drawText` на SkParagraph

Сделано:

- Native `dui_draw_text` больше не использует `SkCanvas::drawSimpleText`: текст строится как SkParagraph-параграф через общий хелпер `create_paragraph`, который теперь используют и `dui_text_layout_create`, и legacy-путь. Shaping, fallback-шрифты и Unicode работают на обоих путях.
- Вынесен общий `create_paragraph(...)`; шрифт-менеджер, `SkUnicode` и `FontCollection` стали статическими синглами — раньше `SkFontMgr_New_DirectWrite()` создавался на каждый вызов, что недопустимо для пути, вызываемого каждый кадр.
- На окне добавлен кэш legacy-текста: раскладка переиспользуется, пока не изменились текст, размер шрифта и scale; цвет применяется через `updateForegroundPaint` на каждом draw.
- Якорные точки legacy-API сохранены: start — левая кромка, center — середина, end — правая кромка; baseline по-прежнему на `y + font_size`. Текст не переносится.
- Исправлен paint-range в `dui_text_layout_draw`: foreground paint задавался в UTF-8 байтах вместо UTF-16 offsets, из-за чего диапазон не покрывал весь не-ASCII текст.
- ABI `dui_native` поднят до версии 2: `dui_draw_text` возвращает `int32_t` и получает out-параметр `out_width`; обновлены header, C++, Dart typedef, lookup и вызов. Native library пересобрана.

Проверено:

- `dart analyze` — без замечаний; `dart format` — без изменений.
- `dart test` — 235/235; `dart test --exclude-tags clipboard` — 231/231.
- Native-тест «text drawing uses the same shaped metrics as the text layout»: ширина, возвращённая `dui_draw_text`, совпадает с измерением `dui_text_layout_create` для того же текста, шрифта и scale — legacy-путь теперь даёт те же метрики, что и layout-путь.
- Native-тест «text drawing accepts Unicode and every alignment»: ASCII, кириллица, emoji и RTL-строка рисуются во всех трёх выравниваниях.
- `example/native_frame_benchmark.dart`: idle CPU 1.54% — на уровне зафиксированных 1.53–1.54%. Без кэша раскладки было 3.08%, то есть shaped-текст на каждом кадре стоил ~16 мс CPU за секунду.
- Native-смоуки (smoke, textbox, aqua button, items control, scroll viewer) проходят.

Не проверено:

- Визуально shaped-текст legacy-API (FPS-overlay в `--diagnostics`) не подтверждён пользователем.
- macOS/Linux сборка и поведение не проверялись: там `SkFontMgr_New_CoreText`/`FontConfig` и другой fallback-путь.
- Headless-раскладка по-прежнему рисует через `context.drawText` без shaping — это детерминированный тестовый рендерер, shaping в нём не предусмотрен.

Следующий шаг:

- P1 recursive `dispose()` по дереву контролов; затем этап 8.4 CI.

### 2026-11-26 — P0, реальное измерение TextBox

Сделано:

- `TextBox.measureCore()` больше не оценивает ширину по числу символов: desired size считается по метрикам `TextLayout` (ширина/высота раскладки + content padding 16/8, минимум 80×30).
- Добавлено свойство `TextBox.fontSize` (по умолчанию 14) с `affectsMeasure`/`affectsPaint`; оно же используется при раскладке текста, поэтому measure и render считаются по одним метрикам.
- Измерение клампится к available width. Прежняя формула `clamp(80, available)` бросала `ArgumentError`, если контейнер был уже 80 px — это воспроизведено и закрыто.
- Раздельные кэши раскладки для measure и render: IME composition не вытесняет раскладку измерения, а в steady state держится одна native-раскладка.
- `onMounted`/`onUnmounted` переизмеряют контрол, чтобы смена backend (headless → native) и remount не оставляли устаревший размер.
- Четыре native clipboard-теста помечены тегом `clipboard`, тег объявлен в `dart_test.yaml`.

Проверено:

- `dart analyze` — без замечаний; `dart format` — без изменений.
- `dart test` — 233/233; `dart test --exclude-tags clipboard` — 229/229.
- Новый `test/text_box_measurement_test.dart` (5 тестов): ширина `TextBox` = ширина `Label` + 16 и высота = высота `Label` + 8; масштабирование с `fontSize`; клампинг к узкому available width; переизмерение при смене текста; корректность после remount.
- Native-тест `TextBox measures with native text metrics` подтверждает ту же формулу на SkParagraph-метриках и рост измерения при смене текста.
- `example/native_scroll_viewer.dart --smoke --diagnostics` проходит на Windows (scale 2.0, logical 640×420, physical 1280×840, 3 кадра) — автоматическая часть ручной проверки ScrollViewer закрыта.

Обнаружено и исправлено в документации:

- Windows-оболочка съедает `^` до запуска Dart, поэтому команда `dart test --name '^(?!.*clipboard).*$'` из «Команды» деградировала до «совпадает всё» и не исключала clipboard-тесты. Заменена на tag-based `--exclude-tags clipboard`.
- Пункт долга «legacy `drawText`, используемый `TextBox`» устарел: `TextBox` уже рисует через `layout.draw()` и SkParagraph; без shaping остались только публичный `DrawingContext.drawText()`, FPS-overlay диагностики и headless-раскладка. Пункт переформулирован как P1.
- В списке файлов не было `example/native_scroll_viewer.dart` — добавлен.

Не проверено:

- Визуальная проверка нового измерения в native-примерах (TextBox и три поля в `example/native_textbox.dart`) не проводилась — нужен взгляд пользователя.
- macOS/Linux и внешние IME не затрагивались.

Следующий шаг:

- P1: перевести `DrawingContext.drawText()` и native `dui_draw_text` на SkParagraph shaping либо убрать API; затем recursive `dispose()` по дереву контролов.

### 2026-11-26 — этап 8.2, macOS NSOpenPanel

Сделано:

- Добавлен Objective‑C++ backend `native/src/file_dialog_macos.mm`; CMake на Apple включает OBJCXX/ARC и линкует AppKit и weak-linked UniformTypeIdentifiers.
- `NSOpenPanel` настроен для одного файла с title и initial directory. Возврат `SDL_strdup` сохраняет существующий ownership contract.
- При parent используется настоящий SDL `NSWindow` и `beginSheetModalForWindow`; ownerless использует `runModal`. Асинхронный sheet адаптирован к синхронному ABI через текущий `CFRunLoop`.
- Typed filters преобразуются в `UTType` на macOS 11+, с fallback на `allowedFileTypes` для более ранних версий. `*`/`*.*` снимает ограничение.

Проверено:

- Windows native build и Paragraph smoke — успешно, `dart analyze` — без замечаний, полный `dart test` — 227/227.

Не проверено / ограничения:

- macOS-компиляция и реальный dialog не проверялись на Windows-машине. AppKit объединяет extensions всех named filters в один набор `allowedContentTypes`; отдельного переключателя именованных фильтров пока нет.

Следующий шаг:

- На macOS собрать проект и вручную проверить parent/ownerless, выбор/отмену, filters/initialDirectory и Unicode path через `example/native_open_file_dialog.dart`.

### 2026-11-26 — этап 8.2, Linux GtkFileDialog

Сделано:

- Linux native build подключает GTK 4.10+ через `pkg-config`; для сборки нужны `pkg-config` и `libgtk-4-dev`.
- `dui_window_open_file_dialog()` использует системный `GtkFileDialog`: title, initial directory и `GListStore` из `GtkFileFilter`; `*.*` нормализуется в GTK pattern `*`.
- Асинхронный `open`/`open_finish` адаптирован к существующему синхронному C ABI через локальный `GMainLoop`. Cancel/Close возвращает `null`, остальные ошибки включают GTK message. Native path по-прежнему выделяется через `SDL_malloc`.
- SDL X11/Wayland handles не выдаются за `GtkWindow*`; при переданном parent Linux пока использует безопасный ownerless fallback. Dart API и Windows backend не изменялись.

Проверено:

- Windows native build и Paragraph smoke — успешно, `dart analyze` — без замечаний, полный `dart test` — 227/227.
- Официальная документация GTK подтверждает async contract, ownership filters/result и коды `GTK_DIALOG_ERROR_DISMISSED`/`CANCELLED`.

Не проверено / ограничения:

- Linux-компиляция, связывание с GTK и реальный диалог на X11/Wayland не проверялись на Windows-машине. GTK parent/modality для SDL window отсутствует.

Следующий шаг:

- На Linux установить `pkg-config`/`libgtk-4-dev`, собрать native library и вручную проверить `example/native_open_file_dialog.dart`; затем macOS `NSOpenPanel`.

### 2026-11-26 — этап 8.2, настройки FileDialog в свойствах

Сделано:

- `title`, `initialDirectory` и `filters` перенесены из аргументов `showOpen()` в mutable properties экземпляра `FileDialog`.
- `showOpen([Window? parent])` теперь принимает только optional positional parent. Backend contract и legacy `Window` API сохраняют передачу настроек.
- Пример настраивает один reusable dialog через cascade и использует `try`/`on Exception` вокруг `showOpen(parent)` для обоих режимов.

Проверено:

- Пользователь подтвердил предыдущие filters/initialDirectory на Windows.
- `dart analyze` — без замечаний; полный `dart test` — 227/227. Native code в этом шаге не менялся.

Следующий шаг:

- Linux `GtkFileDialog` для того же property-based standalone API.

### 2026-11-26 — этап 8.2, filters и initialDirectory

Сделано:

- `FileDialog.showOpen()` и compatibility API получили `initialDirectory` и typed `FileDialogFilter(name, extensions)`. Поддерживаются `txt`/`.txt`, составные фильтры и `*` для всех файлов.
- C ABI передаёт UTF-8 initial directory и массив filter specs. Windows использует `SHCreateItemFromParsingName` + `IFileDialog.SetFolder` и `SetFileTypes` с patterns `*.txt;*.md`.
- Пример задаёт каталог проекта и фильтры `txt/md`/«Все файлы» в parent и ownerless-режимах. Добавлен headless forwarding-тест.

Проверено:

- Пользователь подтвердил предыдущий ownerless-вариант.
- Native library пересобрана, Paragraph smoke успешен; `dart analyze` — без замечаний; полный `dart test` — 227/227.

Не проверено / ограничения:

- Визуальное применение новых фильтров и стартового каталога ещё не проверено. Linux `GtkFileDialog` и macOS `NSOpenPanel` остаются отдельными срезами.

Следующий шаг:

- Ручная проверка filters/initialDirectory, затем Linux `GtkFileDialog`.

### 2026-11-26 — этап 8.2, standalone FileDialog с optional parent

Сделано:

- `FileDialog` стал самостоятельным объектом, связанным с `FileDialogHandler`; `showOpen()` принимает optional `parent` и `title`. Прежний `Window.showOpenFileDialog()` оставлен для совместимости.
- Windows C ABI допускает `NULL` window и передаёт `NULL` owner в `IFileOpenDialog`; parent, если задан, по-прежнему преобразуется в HWND.
- Пример переведён на standalone `FileDialog(host)` и содержит отдельные кнопки для parent/ownerless-диалогов. Добавлены headless-тесты обоих contracts.

Проверено:

- Пользователь подтвердил работу предыдущего Windows-примера с родительским окном.
- Native library пересобрана, Paragraph smoke успешен; `dart analyze` — без замечаний; полный `dart test` — 226/226.

Не проверено / ограничения:

- Реальный ownerless-вариант после изменения API не запускался; Unicode path и native error behavior по-прежнему требуют ручной проверки.

Следующий шаг:

- Проверить ownerless-диалог вручную, затем добавить filters/initial directory.

### 2026-11-26 — этап 8.2, Windows system open-file dialog

Сделано:

- Добавлены backend-independent `FileDialogHandler` и `Window`/`WindowHost.showOpenFileDialog({String? title})` для выбора одного файла. Без backend и при отмене возвращается `null`; native errors преобразуются в `StateError`.
- C ABI и Dart FFI получили open-file call и явное освобождение возвращаемого UTF-8 path. Windows backend использует системный `IFileOpenDialog` с owner HWND и `FOS_FILEMUSTEXIST | FOS_PATHMUSTEXIST`.
- Добавлены три headless contract-теста и `example/native_open_file_dialog.dart` для ручной проверки выбора и отмены.

Проверено:

- Native library пересобрана с готовыми SDL/Skia dependencies; Paragraph smoke — успешно.
- `dart analyze` — без замечаний; полный `dart test` — 224/224.
- `git diff --check` — без ошибок, только LF→CRLF warnings.

Не проверено / ограничения:

- Реальный системный диалог не запускался, поэтому выбор, отмена, Unicode path и owner behavior требуют ручной проверки. Filters и initial directory отсутствуют. Linux `GtkFileDialog` и macOS `NSOpenPanel` не реализованы в этом Windows-срезе.
- Полный bootstrap повторно запускал GN и остановился из-за отсутствующего `ProgramFiles(x86)` в среде; изменённая native library затем успешно настроена и собрана напрямую с уже готовыми зависимостями.

Следующий шаг:

- Ручная проверка примера, затем filters/initial directory отдельным небольшим срезом.

### 2026-11-26 — этап 8.2, clipboard MIME enumeration и snapshot cleanup

Сделано:

- В C ABI, Dart FFI, `WindowHost`, `Window` и `ClipboardHandler` добавлены `readClipboardMimeTypes()` и `clearClipboard()` с native реализациями и bounded retry очистки.
- Native enumeration объединяет SDL MIME list и Windows CF_HTML с дедупликацией; C ABI ownership покрывает массив и отдельные strings.
- Все clipboard integration-тесты сохраняют полный доступный MIME snapshot и восстанавливают его в `finally`; пустой snapshot восстанавливается через clear вместо записи пустого текста.
- Добавлена регрессия snapshot/restore для plain text, HTML, XHTML, binary, empty payload и исходно пустого состояния.

Проверено:

- Native library пересобрана; `dart analyze` — без замечаний.
- Четыре native clipboard-сценария прошли трижды; полный `dart test` — 221/221.
- `git diff --check` — без ошибок, только LF→CRLF warnings.

Не проверено / ограничения:

- Snapshot включает форматы, перечисляемые SDL/CF_HTML MIME API; произвольные native-only formats вне этого API не сохраняются. Ручная проверка HTML в сторонних приложениях не выполнялась.

Следующий шаг:

- Первый open-file dialog vertical slice.

### 2026-11-26 — этап 8.2, backend-independent formatted clipboard API

Сделано:

- Добавлены `ClipboardMimeTypes.plainText/html` и методы `writeClipboardData`, `hasClipboardData`, `readClipboardData` в `Window` и `WindowHost`; binary data представлены `Uint8List`, без FFI-типов в публичном `dui.dart`.
- `ClipboardHandler` вынесен в `src/clipboard.dart`; `SdlSkiaHost` делегирует formatted calls существующему native bindings API. Без handler сохраняется безопасное `false`/`null` поведение.
- Добавлены headless contract tests и native integration через публичный `Window` API. Native clipboard integration оставлен в одном файле, чтобы параллельные test suites не конкурировали за системный clipboard.

Проверено:

- `dart analyze` — без замечаний; полный `dart test` — 220/220.
- Headless round-trip проверяет HTML, binary с нулевыми байтами, empty payload и missing format; native integration проверяет Unicode plain text и CF_HTML через `WindowHost`.
- `git diff --check` — без ошибок, только LF→CRLF warnings.

Следующий шаг:

- Сохранение и восстановление полного прежнего MIME-набора в clipboard integration cleanup; ручная проверка HTML в сторонних приложениях остаётся открытой.

### 2026-11-26 — этап 8.2, Windows CF_HTML

Сделано:

- `text/html` на Windows исключён из SDL text MIME mapping и обрабатывается через registered `HTML Format`/`CF_HTML` с `OpenClipboard` bounded retry.
- Запись формирует CF_HTML header с UTF-8 byte offsets и fragment markers; чтение возвращает fragment по markers либо numeric offsets, без служебного header. HTML-only write поддержан без передачи пустого MIME-списка в SDL.
- Остальные MIME-форматы по-прежнему записываются через SDL и сохраняются при добавлении CF_HTML. Integration-тест расширен настоящим `text/html` round-trip с кириллицей и emoji наряду с XHTML, binary и empty payload.

Проверено:

- Оба clipboard-теста прошли трижды подряд; полный `dart test` — 217/217.
- Native library пересобрана, `dart analyze` — без замечаний, `git diff --check` — без ошибок, только LF→CRLF warnings.

Не проверено / ограничения:

- Ручная вставка HTML в Word, браузер и другие сторонние приложения не выполнялась. Linux/macOS в этом шаге не запускались; CF_HTML изолирован Windows guards.

Следующий шаг:

- Backend-independent formatted clipboard API и сохранение полного прежнего MIME-набора в integration cleanup.

### 2026-11-26 — этап 8.2, стабилизация Windows clipboard

Сделано:

- Native text и formatted writes используют bounded retry на Windows: до 12 попыток с паузой 25 мс (максимум около 275 мс ожидания сверх внутренних retry SDL). На остальных ОС остаётся одна попытка.
- `dui_clipboard_get_data` различает missing format и существующий empty payload: для последнего возвращает освобождаемый SDL buffer нулевой логической длины вместо `NULL`.

Проверено:

- Оба clipboard integration-теста трижды подряд прошли, включая восстановление прежнего plain text и empty custom payload.
- Полный `dart test` — все 217 тестов проходят, включая оба Windows clipboard-сценария. Ранее воспроизводимый `Couldn't open clipboard` в этих прогонах не возник.
- Native library пересобрана; `git diff --check` — без ошибок, только известные LF→CRLF warnings.

Следующий шаг:

- Windows CF_HTML и backend-independent formatted clipboard API; сохранение полного прежнего MIME-набора в integration cleanup.

### 2026-11-26 — этап 8.2, универсальный MIME clipboard

Сделано:

- В C ABI/C++ добавлены `dui_clipboard_set_data`, `has_data`, `get_data`, `free_data`. SDL delayed-rendering callback читает native-owned копии MIME payloads; cleanup освобождает их при замене clipboard.
- В Dart FFI добавлены `writeClipboardData`, `hasClipboardData`, `readClipboardData`; бинарные buffers передаются с explicit lengths, поэтому поддерживаются нулевые байты и empty payloads. Прежний text API не изменён.
- Добавлен native integration-тест для одновременных `text/plain`, `application/xhtml+xml`, custom binary и custom empty форматов.

Проверено:

- `dart analyze` — без замечаний; `dui_native.dll` пересобрана без warnings.
- Все round-trip assertions нового теста проходят, включая совместимость formatted write с прежним `readClipboardText()`.
- `dart test --name '^(?!.*clipboard).*$'` — все 214 тестов проходят.

Не проверено / ограничения:

- Новый тест дважды завершился известной ошибкой `Couldn't open clipboard` только при восстановлении прежнего системного значения; старый text clipboard тест воспроизвёл ту же ошибку. Сами операции formatted round-trip до cleanup успешны.
- SDL Windows обрабатывает любой `text/*` как `CF_UNICODETEXT`: попытка round-trip `text/html` вернула plain text. CF_HTML требует platform-specific реализации; тест использует `application/xhtml+xml`, не выдавая его за системный HTML clipboard.
- Integration-тест восстанавливает только прежний plain text, не весь прежний MIME-набор. Linux/macOS не запускались.

Следующий шаг:

- Стабилизировать Windows clipboard cleanup, затем добавить CF_HTML и backend-independent formatted API.

### 2026-11-26 — пример Aqua Button

Сделано:

- Добавлен `example/native_aqua_button.dart`: named `Style<Button>` назначает persistent Aqua template с белым content label и сохранением focus ring. После визуальной проверки прямоугольная поверхность заменена капсулой со скруглёнными краями, внутренней светлой кромкой и верхним полупрозрачным глянцевым бликом.
- `Control.isPointerOver` переведён на typed `DuiProperty`; Window обновляет hover для logical path hit-tested element и очищает его при выходе, смене content и закрытии окна.
- `Border.color` и `Border.padding` переведены на `DuiProperty`, поэтому поверхность шаблона поддерживает bindings.
- Комбинированный binding примера переключает normal/hover/pressed colors без пересоздания template subtree. Поддержаны `--diagnostics` и автоматический `--smoke`.
- В `DrawingContext`, recording renderer, FFI bindings, C ABI и Skia backend добавлен `drawRoundedRect`/`dui_draw_rounded_rect` с fill/stroke; native ABI-тест вызывает его в активном кадре, recording-тест проверяет геометрию, Paint и strokeWidth.
- `ControlTemplate.focusRingShape` позволяет шаблону выбрать `rectangle` или `capsule`; Aqua использует капсульный контур вместо прежнего прямоугольного, default-рендеринг остальных контролов не изменён. Тест проверяет геометрию capsule ring и отсутствие прямоугольных полос.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- `cmake --build native/build --parallel` — `dui_native.dll` успешно пересобрана.
- `dart run example/native_aqua_button.dart --smoke --diagnostics` — успешно: hover, pressed, pointer click, Space и template identity проверены, 3 кадра; scale 2.0, logical 520×320, physical 1040×640.
- `dart test --name '^(?!.*clipboard).*$'` — все 214 тестов проходят.
- `git diff --check` — без ошибок; только известные предупреждения LF→CRLF.

Не проверено:

- Интерактивный визуальный результат пока не подтверждён пользователем; smoke проверяет состояния и native render/present автоматически.

Следующий шаг:

- Ручная проверка Aqua-примера; затем этап 8.1 — semantics и accessibility.

### 2026-11-26 — этап 7.4, styles и control templates

Сделано:

- Добавлены generic `Style<TOwner>` с необязательным именем и `DuiSetter<TOwner, T>`. `UIElement.styleProperty` применяет setters через style layer, обновляет общие свойства при смене style и очищает удалённые setters. Несовместимые target types отклоняются.
- Добавлены `PropertyBinding` и `MappedBinding` для typed property/template bindings без строковых paths и reflection.
- `Button.isPressed` переведён на `DuiProperty`; добавлены `Button.templateProperty`, `ControlTemplate<Button>` и доступный для проверок persistent `templateRoot`.
- `ContentPresenter` переносит исходный content в visual subtree и синхронизирует последующие replacements. Обычные property/content changes не пересоздают template root.
- Custom template полностью заменяет default Button visuals, но pointer/keyboard activation и focus ring сохраняются. При замене template старое subtree отсоединяется и его bindings освобождаются; content не dispose и сохраняет identity.
- Добавлены 4 теста `test/styles_test.dart` и 3 теста `test/control_template_test.dart`. C ABI и native C++ не изменялись.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Целевой прогон styles/templates/Button keyboard/focus/DataContext/value precedence — все 35 тестов проходят.
- `dart test --name '^(?!.*clipboard).*$'` — все 212 тестов проходят.
- `git diff --check` — без ошибок; только известные предупреждения LF→CRLF.

Ограничение:

- Control templates реализованы для Button, как требовал критерий этапа; универсальная поддержка остальных контролов и общий recursive dispose остаются отдельными задачами.

Следующий шаг:

- Этап 8.1 — semantics для дерева контролов и accessibility.

### 2026-11-26 — этап 7.3, DataContext

Сделано:

- `DataContext` переведён на `UIElement.dataContextProperty` и общие value layers. Effective context автоматически наследуется по logical tree и рекурсивно обновляется при изменении предка.
- Attach/detach/reparent синхронизируют inherited layer. Local context маскирует ancestor updates до `clearLocalValue()`, bound parent context распространяется по тем же правилам.
- Добавлены `dataContextAs<T>()` и `requireDataContext<T>()`; строковые paths, reflection и кодогенерация не используются. `effectiveDataContext` сохранён как compatibility alias.
- `ItemsControl` продолжает задавать item как local context корня шаблона; вложенные контролы теперь автоматически наследуют item.
- Добавлены 6 тестов `test/data_context_test.dart`: recursive inheritance/notifications, local mask, binding propagation, detach/reparent, typed accessors и item context. C ABI и native C++ не изменялись.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- `dart test test/data_context_test.dart test/items_control_test.dart test/value_precedence_test.dart` — все 26 тестов проходят.
- `dart test --name '^(?!.*clipboard).*$'` — все 205 тестов проходят.
- `git diff --check` — без ошибок; только известное предупреждение LF→CRLF.

Следующий шаг:

- Этап 7.4 — styles и persistent control templates.

### 2026-11-26 — этап 7.2, приоритеты значений

Сделано:

- Реализована цепочка `default < inherited < style < binding < local < animation` с `DuiValueSource`, `getValueSource()` и отдельными set/clear API для inherited, style, local и animation слоёв.
- One-way local маскирует binding без отмены подписки; очистка local восстанавливает актуальное binding value. Новый binding заменяет прежний явный local, а cancel сохраняет binding value как local только при отсутствии явного local поверх него.
- Two-way setter продолжает писать в источник под animation mask. Nullable values различаются по наличию записи в слое; constructor defaults не создают блокирующий local.
- Property notifications публикуются только при изменении effective value. Замена binding поверх local сохраняет корректное previous value.
- Добавлены 9 тестов `test/value_precedence_test.dart`: вся цепочка, masked bindings, animation notifications, замена/отмена binding, nullable, two-way под animation и constructor defaults. C ABI и native C++ не изменялись.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- `dart test test/value_precedence_test.dart test/bindings_test.dart` — все 22 теста проходят.
- `dart test --name '^(?!.*clipboard).*$'` — все 199 тестов проходят.
- `git diff --check` — без ошибок; только известное предупреждение LF→CRLF.

Следующий шаг:

- Этап 7.3 — наследование `DataContext` по logical tree и типобезопасные accessors.

### 2026-11-26 — этап 7.1, жизненный цикл bindings

Сделано:

- Зафиксировано поведение `BindingSubscription.cancel()`: listener отключается, последнее синхронизированное значение сохраняется как local, повторная отмена безопасна.
- `BindingSubscription` предоставляет property, mode, isCancelled и диагностический `toString()`.
- Добавлен идемпотентный `PropertyOwner.dispose()` с сохранением значений и запретом дальнейших `bind()`/`setValue()`; `ItemsControl.dispose()` теперь также освобождает property subscriptions.
- Two-way writes подавляют reentrant callbacks, не записывают неизменившееся значение, публикуют одно property change и синхронизируются даже если `CallbackBinding.write()` сам не уведомляет listeners.
- Добавлен `BindingException` с property, operation и cause. Initial read нового binding выполняется до отмены прежнего, поэтому ошибка не разрушает рабочую привязку. Read-only source отклоняется для two-way до attach.
- Добавлены 9 binding-тестов и 1 интеграционный тест dispose в ItemsControl. C ABI и native C++ не изменялись.

Проверено:

- `dart analyze` — без замечаний.
- `dart test --name '^(?!.*clipboard).*$'` — 190 тестов проходят, включая 13 binding-тестов и 17 ItemsControl/virtualization-тестов.
- `git diff --check` — без ошибок.

Следующий шаг:

- Этап 7.2: зафиксировать приоритеты значений и добавить их без изменения cancel/dispose semantics.

### 2026-11-26 — этап 6, коллекции и виртуализация

Сделано:

- Добавлены `ObservableCollection<T>`, `CollectionChangedEvent<T>`, `CollectionChangeAction` и `CollectionSubscription`: точечные add/insert/remove/replace/move/reset, snapshot listeners, cancellation и строгий dispose.
- Добавлены `ItemsControl<T>`, `ItemTemplate<T>`, `ItemKeySelector<T>` и `VirtualizingStackPanel<T>` с публичными exports. Поддерживаются persistent keyed identity, `dataContext`, lifecycle удаляемых элементов и смена источника.
- Виртуализация использует viewport непосредственного `ScrollViewer`, видимый диапазон с buffer, estimated extent и измеренные переменные высоты. Повторный layout и move сохраняют подходящие существующие элементы; recycling очищает focus и не переносит selection в новый контейнер.
- Добавлены 16 тестов: события/подписки/dispose коллекции, точечные изменения без пересоздания siblings, keyed move/reset, focus/unmount, смена source, 100 000 элементов, прокрутка к середине/концу, bounds, variable heights и recycling.
- Добавлен `example/native_items_control.dart`: 100 000 строк фиксированной высоты 24, интерактивный `ScrollViewer`, `--smoke --diagnostics`, проверки начала/середины/конца и 3 автоматических кадра.
- C ABI и native C++ не изменялись.

Проверено:

- `dart analyze` — без замечаний.
- `dart test --name '^(?!.*clipboard).*$'` — 180 тестов проходят; два известных Windows clipboard-сценария исключены.
- `dart run example/native_items_control.dart --smoke --diagnostics` — успешно, конечный viewport содержит 16 контейнеров, extent=2 400 000, 3 кадра.
- Предупреждение `SkIcuLoader` о копии `icudtl.dat` рядом с Dart executable остаётся известным и не влияет на результат; native backend использует копию рядом с `dui_native.dll`.
- Пользователь вручную проверил интерактивный пример и подтвердил корректную работу.

Не проверено:

- Поведение на Linux/macOS и на нескольких display scales.
- Для переменной высоты estimate уточняется по мере измерения; offset может требовать последующего layout pass, поэтому native smoke намеренно использует фиксированную высоту строк.

Следующий шаг на момент записи:

- Этап 7.1 — строгий lifecycle bindings; впоследствии выполнен.

### 2026-11-26 — этап 5.4, ScrollViewer

Сделано:

- Добавлены `ScrollViewer` и `ScrollBarVisibility { disabled, hidden, auto, visible }`. Content измеряется с бесконечным constraint по разрешённым осям; viewport, extent, offsets и видимость Auto scrollbars пересчитываются с учётом перекрёстного влияния полос.
- Реализованы программная прокрутка, mouse wheel с scroll chaining, клавиши arrows/PageUp/PageDown/Home/End через bubbling от focused descendants, page click по track и thumb dragging с pointer capture.
- Исправлено падение при перетаскивании thumb перед началом track: вычисленный drag offset ограничивается нулём до вызова validating `scrollTo()`. Регрессионный сценарий проверяет обе оси на нижней и верхней границах.
- Исправлено отсутствие визуальной прокрутки во вложенном примере: `UIElement.invalidateArrange()` теперь инвалидирует родительскую цепочку, поэтому закэшированный DockPanel повторно вызывает arrange детей. Регрессионный тест подтверждает не только offset, но и фактические content bounds.
- Render помещает content в viewport clip, hit test отклоняет content вне viewport и направляет scrollbar input в `ScrollViewer`. Изменение offsets инвалидирует arrange и публикует property notifications.
- В routed events добавлен `mouseWheel`; SDL `SDL_EVENT_MOUSE_WHEEL` передаёт позицию и обе delta через существующий `DuiEvent` без изменения его layout. Native key mapping дополнен arrows и PageUp/PageDown.
- Добавлены `example/native_scroll_viewer.dart` с типовым окном настроек и 11 тестов `test/scroll_viewer_test.dart`: viewport/extent, visibility modes, offsets, wheel, keyboard, clipping, hit testing, thumb drag, track click и shrink.
- Пример расширен до критерия готовности этапа 5: корневой DockPanel с header/footer, ScrollViewer как fill, секции на DockPanel и Auto/Star Grid, действия обновляют bound status. Абсолютное позиционирование не используется; добавлен `EdgeInsets.only()`.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Все 11 ScrollViewer-тестов проходят. Общий прогон с исключением двух clipboard-сценариев — все 164 теста проходят.
- Native library успешно пересобрана через CMake/Ninja/Clang; SkParagraph smoke проходит.
- `dart run example/native_scroll_viewer.dart --smoke --diagnostics` — успешно, 3 кадра; проверены DockPanel regions, двунаправленный wheel, PageDown из TextBox, footer Button и соответствие фактических content bounds текущим offsets.
- `git diff --check` — успешно, только известные LF→CRLF warnings.

Не проверено / ограничение:

- Реальные SDL wheel и ручное перетаскивание thumbs ещё не подтверждены пользователем; native smoke использует Dart dispatch и проверяет реальное native render/present. Известный Windows clipboard-сбой не исправлялся.

Следующий шаг:

- Ручная проверка ScrollViewer; затем стабилизация Windows clipboard согласно порядку ближайших задач.

### 2026-11-26 — этап 5.3, RowSpan и ColumnSpan

Сделано:

- Добавлены attached `Grid.rowSpanProperty` и `Grid.columnSpanProperty` со статическими getters/setters. Значения по умолчанию равны 1; значения меньше 1, выход начальной ячейки или всего диапазона за definitions отклоняются.
- Spanning-children измеряются отдельно от одиночных по объединённым tracks и промежуточным gaps. Дефицит равномерно распределяется между Auto-tracks диапазона; при бесконечном constraint без Auto используются Star-tracks. После роста Auto конечные Star-доли пересчитываются.
- Arrange объединяет уже HiDPI-округлённые границы первого и последнего track, включая промежуточные gaps. Повторный measure сохраняет wrapping и учёт объединённой ширины столбцов.
- Добавлены 8 тестов `test/grid_test.dart`: ColumnSpan/RowSpan с gaps, рост Auto и invalidation, перерасчёт Star, бесконечные Star constraints, HiDPI 1.25 и validation.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Все 18 Grid-тестов проходят. Общий прогон с исключением двух clipboard-сценариев — все 153 теста проходят.
- `git diff --check` — успешно, только известные LF→CRLF warnings.

Не проверено / ограничение:

- Распределение дефицита между tracks остаётся упрощённым. Отдельный визуальный пример не добавлялся; C++ и native ABI не менялись.

Следующий шаг:

- Стабилизация Windows clipboard согласно порядку ближайших задач, затем ScrollViewer.

### 2026-11-26 — этап 5.3, базовый Grid

Сделано:

- Добавлены `GridLength` (`Auto`, validated `Pixel`, weighted `Star`), `RowDefinition`, `ColumnDefinition` и наблюдаемые definition lists. Изменение длины или состава definitions инвалидирует measure Grid.
- `Grid` получил attached `row`/`column`, `rowSpacing`/`columnSpacing`, render/hit-testing детей и exports. Пустые definitions создают одну Star-строку и столбец; отрицательные индексы и выход за definitions отклоняются.
- Auto и Pixel измеряются до Star; при конечном размере Star делит остаток по весам, при бесконечном — измеряется по содержимому. Строки измеряются с фактически разрешёнными ширинами столбцов, включая повторный measure для wrapping.
- Arrange пересчитывает Star под фактический rect и округляет начала/концы tracks к физическим пикселям через `displayScale`, избегая накопления дробных ошибок и щелей.
- Добавлены 10 тестов `test/grid_test.dart`: defaults, Auto/Pixel/Star, weights/gaps, infinite constraints, wrapping measure, definition/attached invalidation, invisible children, HiDPI 1.25 и invalid arguments.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Все 10 Grid-тестов проходят. Общий прогон с исключением двух clipboard-сценариев — все 145 тестов проходят.
- `git diff --check` — успешно, только известные LF→CRLF warnings.

Не проверено / ограничение:

- RowSpan/ColumnSpan не реализованы и остаются открытым пунктом этапа 5.3. Отдельный визуальный пример не добавлялся; C++ и native ABI не менялись.

Следующий шаг:

- Grid RowSpan/ColumnSpan после стабилизации Windows clipboard согласно порядку ближайших задач, затем ScrollViewer.

### 2026-11-26 — этап 5.2, DockPanel

Сделано:

- Добавлены `Dock { left, top, right, bottom }` и `DockPanel` с attached `dockProperty`, статическими `getDock()`/`setDock()` и `lastChildFill = true` по умолчанию. Изменения attached property и `lastChildFill` инвалидируют measure.
- Measure последовательно передаёт remaining constraints, учитывает невидимые дети и возвращает конечный desired size при бесконечной поперечной оси. Arrange распределяет left/top/right/bottom и отдаёт оставшийся rect последнему видимому ребёнку при включённом fill.
- Размеры docked slots включают margin; существующие alignment и min/max применяются внутри slot. Oversized children не создают отрицательное remaining space.
- Добавлены render/hit-testing детей, exports в `dui.dart` и compatibility barrel. Создано 7 координатных тестов `test/dock_panel_test.dart`.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Все 7 DockPanel-тестов проходят. Общий прогон с исключением двух clipboard-сценариев — все 135 тестов проходят.

Не проверено / ограничение:

- Отдельный визуальный пример не добавлялся; поведение проверено measure/arrange координатами. C++ и native ABI не менялись, native smoke для этого Dart-only шага не запускался.

Следующий шаг:

- Стабилизация Windows clipboard, затем этап 5.3 (Grid).

### 2026-11-26 — FPS overlay для diagnostics

Сделано:

- При `diagnosticsEnabled` (`--diagnostics` во всех native-примерах) `SdlSkiaHost` рисует поверх дерева контролов полупрозрачную плашку `N.N FPS` в правом верхнем углу. До первого измерения отображается `0.0 FPS`.
- FPS вычисляется по монотонному `Stopwatch` и числу фактических present за интервалы не менее 500 мс. Таймер и принудительные invalidate не добавлены: в idle overlay не создаёт дополнительные кадры и сохраняет последнее измеренное значение до следующего present.
- `NativeWindowDiagnostics` получил nullable `framesPerSecond` и включает FPS в строковое представление.
- Добавлена integration-регрессия: отсутствие invalidate не увеличивает present и не обновляет FPS, а отложенный реальный кадр даёт положительное измерение.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Целевые diagnostics contract/FPS-тесты проходят. Общий прогон с исключением двух clipboard-сценариев — все 128 тестов проходят.
- `dart run example/native_smoke.dart --diagnostics` — успешно, 3 event iterations и 1 кадр, counters 1/1/1/1.
- Пользователь вручную подтвердил отображение и работу FPS overlay.

Не проверено / ограничение:

- Значение обновляется только на кадрах, поэтому после прекращения рендеринга остаётся последний семпл, а не принудительно сбрасывается в ноль.
- Общий `python tools/bootstrap_native.py --smoke --diagnostics` остановлен на GN из-за отсутствующей переменной окружения `ProgramFiles(x86)`; C++ не менялся, тот же smoke успешно запущен напрямую через Dart.

Следующий шаг:

- Этап 5.2 (DockPanel) после подтверждения diagnostics; этап завершён следующей записью.

### 2026-11-26 — синхронный render во время live resize

Сделано:

- Причина чёрного окна при перетаскивании: модальный resize Windows не возвращает управление обычному Dart event loop до отпускания мыши. Добавлен SDL event watch, который обрабатывает `SDL_EVENT_WINDOW_RESIZED` и live `SDL_EVENT_WINDOW_EXPOSED` непосредственно во время изменения размера.
- C ABI получил `DuiLiveResizeCallback`, `dui_host_set_live_resize_callback()` и `dui_window_set_size()`. Callback вызывается только на host thread, защищён от рекурсии, а обычное queued resize-событие сохраняется.
- `SdlSkiaHost` регистрирует `NativeCallable.isolateLocal`, обновляет logical size и немедленно выполняет render/present. Ошибки Dart перехватываются внутри callback и повторно выбрасываются при возврате в `pumpEvents`, `waitForEvent` или `presentWindow`; native callable корректно закрывается при dispose.
- При maximize обнаружены ещё две причины чёрной области: `RESIZED` может прийти до фактического изменения backbuffer, а сохранённый SDL renderer viewport/clip способен обрезать новый кадр. Event watch дополнительно обрабатывает `SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED`; logical size для pixel-size/expose берётся через `SDL_GetWindowSize`, а viewport и clip rect сбрасываются перед каждым present.
- `Window.resize()` игнорирует неизменённый размер, поэтому последующее queued событие не создаёт лишний кадр.
- Исправлено несоответствие const в объявлении `dui_window_text_input_active`, из-за которого обновлённая DLL не экспортировала этот существующий символ.
- Интеграционный тест расширен: синхронный Dart callback выполняет `beginFrame/present` до возврата из native `SDL_SetWindowSize`, получает logical size 240×120 и подтверждает увеличение physical backbuffer.

Проверено:

- Native library пересобрана через существующий CMake/Ninja build; `python tools/bootstrap_native.py --check` с явно добавленными tool paths проходит.
- `dart format` и `dart analyze` — без замечаний.
- Целевой `live resize callback`-тест проходит. `dart test --name '^(?!.*clipboard).*$'` — все 128 тестов проходят, включая расширенный resize-тест.
- Два полных `dart test` до первоначального исправления maximize дошли до 128 успешных тестов и остановились только на известном Windows clipboard `Couldn't open clipboard`; ошибка воспроизвелась дважды и оставлена открытой.
- Базовый native smoke — успешно, 3 event iterations. Text gallery smoke — успешно, 3 iterations и 1 кадр; TextBox smoke — успешно, 3 кадра, counters 4/6/4/4.
- Пользователь подтвердил корректный непрерывный resize перетаскиванием границы и maximize двойным щелчком по рамке: вся раскрытая область сразу заполняется UI без чёрных полос.

Не проверено / ограничение:

- Callback работает только на host thread по зафиксированному ABI threading contract; Linux/macOS не запускались.

Следующий шаг:

- Стабилизация Windows clipboard, после этого этап 5.2.

### 2026-11-26 — этап 5.1, layout constraints и alignment

Сделано:

- В `UIElement` добавлены `minWidth`/`maxWidth`, `minHeight`/`maxHeight`, `margin`, `horizontalAlignment` и `verticalAlignment`; значения проверяются, изменения constraints/margin вызывают invalidate measure, а alignment — invalidate arrange.
- Разделены `desiredSize` (включая margin), `arrangedSize` (выделенный слот) и `bounds` (фактический прямоугольник после margin и выравнивания). Поддержаны left/top, center, right/bottom и stretch; stretch остаётся поведением по умолчанию.
- Measure cache теперь зависит от `availableSize`; нарушения диапазонов, NaN и бесконечный arrange rect отклоняются. Минимальный desired size может превышать доступный размер, но arrange ограничивает фактические bounds слотом.
- `StackPanel` передаёт бесконечность по главной оси при measure. `Label` при drawing использует layout для фактической ширины bounds.
- Для `Point`, `Rect` и `EdgeInsets` добавлены value equality/hashCode. Добавлено 11 тестов `test/layout_constraints_test.dart` на constraints, margin, alignment, cache invalidation и infinite text width.
- Подтверждено, что существующий native backend уже принимает `maxWidth = double.infinity`; C ABI/C++ не менялись.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Полный `dart test` — все 128 тестов проходят, включая native infinite-width layout.
- `git diff --check` — успешно.

Не проверено / ограничение:

- `python tools/bootstrap_native.py --check` остановлен: в `PATH` отсутствуют `cmake` и `ninja`. Native-код не менялся, существующая native library использована полным тестовым набором.
- Новых визуальных smoke-примеров для constraints не добавлено; поведение проверено координатными unit/integration-тестами. Linux/macOS и ручной визуальный контроль не выполнялись.

Следующий шаг:

- Этап 5.2: DockPanel, attached `Dock` и last-child-fill.

### 2026-11-25 — переименование TextBlock в Label

Сделано:

- Readonly-текстовый контрол полностью переименован из `TextBlock` в `Label`, чтобы явно отличать его от редактируемого `TextBox`.
- `lib/src/text_block.dart` переименован в `lib/src/label.dart`, тест — в `test/label_layout_test.dart`; exports, bindings, примеры и все тесты используют `Label`.
- Compatibility alias специально не сохранён: публичный API содержит только однозначное имя `Label`.
- Текущие разделы плана обновлены; прежние записи журнала сохранены как историческая терминология соответствующих этапов.

Проверено:

- Поиск по Dart-коду не находит `TextBlock` или `text_block`.
- `dart format`, `dart analyze` — без замечаний.
- Полный `dart test` — все 117 тестов проходят.

Следующий шаг:

- Этап 5.1: min/max constraints, margin, alignment и infinite constraints native text layout.

### 2026-11-25 — этап 4.3, профилирование и кэширование

Сделано:

- Добавлен `example/native_frame_benchmark.dart`: после 1 с idle выполняет 60 периодических async updates, измеряет invalidate→present latency и counters. На Windows process CPU читается через `GetProcessTimes`; на других ОС CPU сообщается как unsupported.
- Подтверждено существующее кэширование `TextLayout` в `TextBlock` и `TextBox`: полный `TextLayoutOptions`, identity factory, повторное использование и disposal при замене/unmount уже реализованы и покрыты тестами.
- По результатам замеров не добавлены paths/paints cache, damage rectangles или retained GPU scene graph. C ABI/C++ и scheduler не менялись.

Проверено:

- `dart format example/native_frame_benchmark.dart` и `dart analyze` — без замечаний.
- Полный `dart test` — все 117 тестов проходят, включая clipboard.
- Первый benchmark: idle wall 1013.5 мс, process CPU 15.6 мс (1.54%); counters 2/2/2/2. Выполнено 60 updates за 60 кадров; latency average 15.48 мс, median 16.49 мс, max 16.98 мс. Итоговые counters 62/62/62/62; общий process CPU 7.70%.
- Повторный benchmark: idle wall 1018.4 мс, process CPU 15.6 мс (1.53%); те же counters. Latency average 12.05 мс, median 16.28 мс, max 17.10 мс; общий process CPU 7.71%.
- `git diff --check` — успешно.

Ограничения:

- CPU измерен только для benchmark-процесса на Windows, без системного профилирования и энергопотребления. Физический ввод, Linux и macOS не проверялись; async latency не равна измеренной задержке аппаратного ввода.
- Предел wait 16 мс остаётся сознательным компромиссом для Dart timers; дальнейшая event-driven интеграция отложена как P2.

Следующий шаг:

- Этап 5.1: min/max constraints, margin, alignment и infinite constraints native text layout.

### 2026-11-25 — этап 4.2, централизованный scheduler

Сделано:

- Добавлен `lib/src/frame_scheduler.dart`: повторные invalidate объединяются, scheduled counter и wake-up callback срабатывают один раз на ожидающий кадр. `tryBeginFrame()` снимает запрос до layout/paint, поэтому invalidate во время paint сохраняется для следующего кадра.
- `Window.updateLayout()` централизует measure/arrange для rendering и pointer hit-testing; guard запрещает рекурсивный layout и восстанавливается через `finally`. `renderFrame()` отдельно выполняет layout и paint passes и ничего не делает без scheduled frame.
- Добавлены counters `scheduledFrameCount`, `layoutPassCount`, `paintPassCount`; `NativeWindowDiagnostics` выводит `scheduled/layout/painted/presented`, сохраняя `renderFrameCount` как alias painted.
- Добавлены C ABI `dui_host_wake_up`, SDL user event через `SDL_PushEvent()`, Dart typedef/lookup/bindings и `SdlSkiaHost` frame request handler с отсоединением при close.
- `waitForEvent()` по умолчанию ограничен 16 мс, чтобы вернуть управление Dart timers; он не ждёт, если кадр уже запланирован. Интерактивные примеры дополнительно уступают event loop через `await Future.delayed(Duration.zero)` без периодического render.
- Добавлены 3 scheduler unit-теста и native async integration-тест `Timer → invalidate → один кадр`; null wake-up проверен в ABI-тесте. Исправлено сохранение прежнего headless pointer hit-testing для невидимого окна.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Native library пересобрана после изменения C ABI/C++; Paragraph smoke `width=124.945, height=21`.
- Полный `dart test` — все 117 тестов проходят, включая Windows clipboard и async scheduler.
- Базовый native smoke — успешно: 3 event iterations, 2 кадра; scheduled=2, layout=2, painted=2, presented=2.
- Text gallery smoke — успешно: 3 event iterations, 2 кадра; scheduled=2, layout=2, painted=2, presented=2.
- TextBox native smoke — успешно: 3 кадра; scheduled=4, layout=6, painted=4, presented=4. Дополнительные layout passes принадлежат pointer hit-testing.

Не проверено / ограничение:

- Ручной idle CPU/input latency, физический ввод, Linux и macOS не проверялись.
- Ограниченный 16 мс wait обслуживает Dart timers, но не является полностью event-driven async integration; оценить необходимость дальнейшей оптимизации при профилировании 4.3.

Следующий шаг:

- Этап 4.3: профилирование и кэширование только по результатам измерений.

### 2026-11-25 — этап 4.1, render on demand

Сделано:

- `SdlSkiaHost.presentWindow()` пропускает render/present для закрытого, невидимого и не имеющего scheduled frame окна. После invalidate выполняется один новый кадр; SDL expose/resize по-прежнему могут запланировать кадр.
- Добавлены C ABI `dui_host_wait_event`, общий C++ `translate_event()` для poll/wait и блокирующий `SDL_WaitEventTimeout()` с `timeout_ms == -1`.
- Dart FFI получил typedef, lookup, `NativeBindings.hostWaitEvent`, `waitEvent()` и общий `_decodeEvent()`; `SdlSkiaHost.waitForEvent()` диспетчеризует полученное событие.
- Интерактивные циклы counter, text gallery и TextBox ждут SDL-событие вместо polling с задержкой 8 мс. SDL renderer включает VSync через `SDL_SetRenderVSync(renderer, 1)` и отклоняет создание окна при ошибке.
- Добавлены ABI-проверка `hostWaitEvent()` с null и integration-тест counters: 1/1 после show и повторных unchanged present, затем 2/2 после изменения текста и снова 2/2 без invalidate.
- Smoke-сообщения базового примера и gallery разделяют event iterations и фактически rendered frames.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Native library пересобрана после изменения C ABI/C++; Paragraph smoke `width=124.945, height=21`.
- Полный `dart test` — все 113 тестов проходят, включая новый render-on-demand и Windows clipboard.
- Базовый native smoke — успешно: 3 event iterations, 2 кадра; scale 2.0, logical 320×200, physical 640×400, renderFrame=2, present=2.
- TextBox native smoke — успешно: 3 кадра; logical 760×590, physical 1520×1180, renderFrame=4, present=4.
- Text gallery native smoke — успешно: 3 event iterations, 2 кадра; logical 960×800, physical 1920×1600, renderFrame=2, present=2.

Не проверено / ограничение:

- Ручной замер idle CPU, физический ввод, Linux и macOS не проверялись.
- Блокирующий wait реагирует на SDL events, но программный Dart invalidate из async callback сам по себе SDL event queue не пробуждает; wake-up остаётся частью scheduler-модели 4.2.

Следующий шаг:

- Этап 4.2: централизованный scheduler и wake-up для программных invalidate.

### 2026-11-25 — этап 3.3, keyboard activation

Сделано:

- `Button` обрабатывает routed Space/Enter, вызывает click handlers один раз на событие и устанавливает `handled`; вложенный parent Button не активируется повторно. Disabled Button и Ctrl/Cmd-модифицированные комбинации игнорируются.
- `KeyEventArgs` и `Window.dispatchKeyDown()` получили `physicalKeyCode` и `logicalKeyCode`; программные вызовы без кодов сохраняют прежнюю совместимость через значение 0.
- В `DuiEvent` добавлен `scan_code`: C++ передаёт SDL scancode, Dart FFI читает его в `NativeEvent.scanCode`, а `SdlSkiaHost` передаёт оба кода в key event. `key_code` остаётся layout-dependent logical key.
- SDL Space и Enter отображаются в имена `space`/`enter`; размер `DuiEvent` увеличен с 72 до 80 байт с учётом выравнивания.
- Добавлены 4 теста `test/button_keyboard_test.dart`; `example/native_smoke.dart` теперь проверяет Enter и Space у реального native Button.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Native library пересобрана после изменения C ABI; `sizeOf<DuiEventStruct>() == 80`.
- Полный `dart test` после пересборки — все 112 тестов проходят, включая clipboard.
- Базовый native smoke — успешно: Button активирован по Enter и Space, 3 кадра, 4 renderFrame и 4 present при scale 2.0.
- TextBox native smoke — успешно: 3 кадра, 4 renderFrame и 4 present; Paragraph smoke `width=124.945, height=21`.

Не проверено:

- Физическая клавиатура и реальные SDL key events вручную, Linux и macOS; key identity и активация проверены программной dispatch-последовательностью.

Следующий шаг:

- Этап 4: render on demand.

### 2026-11-25 — видимое focus-состояние контролов

Сделано:

- Добавлен общий `drawFocusRing()` в `lib/src/focus_decoration.dart`: четыре rectangle-команды рисуют двухпиксельную рамку внутри bounds без расширения layout и clipping наружу.
- `Button` и `TextBox` рисуют рамку только при `isFocused`; существующие pressed background, caret, selection и composition сохранены.
- Добавлены 2 теста `test/focus_rendering_test.dart` на появление/исчезновение рамки, точную геометрию Button и совместимость с caret/disable у TextBox.
- C ABI и C++ не изменялись.

Проверено:

- `dart format` и `dart analyze` — без замечаний.
- Полный `dart test` — все 108 тестов проходят, включая clipboard.
- Полный bootstrap с `--textbox --smoke --diagnostics` — успешно: Paragraph smoke `width=124.945, height=21`; TextBox smoke 3 кадра, 4 renderFrame и 4 present при scale 2.0.

Не проверено:

- Ручной визуальный контроль контраста и рамки на физической клавиатуре, Linux и macOS.

Следующий шаг:

- Этап 3.3: keyboard activation и physical/logical key.

### 2026-11-25 — этап 3.2, Tab traversal

Сделано:

- `FocusManager.moveFocus()` обходит logical tree в прямом порядке с wrap-around; без focused control Tab выбирает первый, Shift+Tab — последний доступный контрол.
- Non-focusable, disabled и невидимые контролы и ветви пропускаются. Используется существующий `Control.isFocusable`; `tabIndex` не добавлен.
- `UIElement.isFocusScope` ограничивает обход ближайшей областью focused control; поддержаны вложенные scope.
- `Window.dispatchKeyDown()` сначала маршрутизирует событие, затем запускает Tab traversal только для необработанного Tab без Ctrl/Cmd. SDL `SDLK_TAB` отображается в `tab`.
- Добавлены 7 тестов `test/focus_traversal_test.dart`; native TextBox smoke проверяет прямой, обратный и циклический переход между тремя полями.
- C ABI и C++ не изменялись.

Проверено:

- `dart format lib example/native_textbox.dart test/focus_traversal_test.dart` и `dart analyze` — без замечаний.
- Первый полный `dart test` завершился известным сбоем Windows clipboard cleanup; отдельный clipboard-тест и повторный полный прогон прошли — все 106 тестов.
- Полный bootstrap с `--textbox --smoke --diagnostics` — успешно: Paragraph smoke `width=124.945, height=21`; TextBox smoke 3 кадра, 4 renderFrame и 4 present при scale 2.0.

Не проверено:

- Физическая клавиатура вручную, Linux и macOS; native smoke использует программную key dispatch-последовательность.

Следующий шаг:

- Этап 3.3: keyboard activation и physical/logical key.

### 2026-11-25 — этап 3.1, FocusManager

Сделано:

- Focus вынесен из `Window` в `FocusManager` без изменения публичного API фокусировки контролов.
- Проверяются mount state, принадлежность окну, `isFocusable`, видимость и доступность контрола и всех его родителей.
- Unmount, disable и hide очищают focus; неявного восстановления после remount/show/enable нет, требуется явный `focus()`.
- Очистка focus при unmount выполняется до `onUnmounted()` и однократно завершает SDL text input.
- Добавлены 5 тестов `test/focus_manager_test.dart` на переключение focus, ограничения и lifecycle.

Проверено:

- `dart format lib test/focus_manager_test.dart` и `dart analyze` — без замечаний.
- Полный `dart test` — все 99 тестов проходят, включая clipboard и существующие text input lifecycle/integration tests.
- Полный bootstrap с `--textbox --smoke --diagnostics` — успешно: Paragraph smoke `width=124.945, height=21`; TextBox smoke 3 кадра, 4 renderFrame и 4 present при scale 2.0.

Не проверено:

- Ручная клавиатурная навигация и поведение на Linux/macOS; этот шаг проверен автоматическими тестами и native smoke на Windows.

Следующий шаг:

- Этап 3.2: Tab traversal по logical tree.

### 2026-11-25 — clipping и видимые selection/caret в TextBox

Сделано:

- `DrawingContext` получил `pushClipRect()`/`popClip()`; добавлены recording-команды и реализация в `NativeDrawingContext`.
- В C ABI/C++/Dart FFI добавлены `dui_window_push_clip_rect` и `dui_window_pop_clip` с проверками active frame и аргументов; native backend использует Skia save/clipRect/restore.
- `TextBox` ограничивает текст и decorations content clip с padding. Обычный selection рисуется через `TextLayout.selectionRects()` до текста.
- Focused `TextBox` с collapsed selection рисует caret через `TextLayout.caretRect()` после текста; при IME composition обычный caret не дублируется. Clip восстанавливается через `finally`.
- Добавлены 5 тестов `test/text_box_rendering_test.dart` и native ABI-проверки null/active clip. Smoke отдельно рисует composition, обычный selection и caret, сохраняя 3 кадра.
- Подсказка `example/native_textbox.dart` обновлена.

Проверено:

- `dart format lib example test` и `dart analyze` — без замечаний.
- Native library пересобрана после C ABI/C++ изменений; новые clip ABI и render-тесты проходят.
- Полный `dart test` — 88 из 89 тестов проходят. Clipboard round-trip успешен, но восстановление пустого прежнего значения падает с `Couldn't open clipboard`; отдельный запуск и дополнительные retry cleanup не помогли, retry-изменение откачено.
- Полный bootstrap с `--textbox --smoke --diagnostics` — успешно: Paragraph smoke `width=124.945, height=21`; TextBox smoke 3 кадра, 4 renderFrame и 4 present при scale 2.0.

Не проверено:

- Ручной визуальный контроль clipping/selection/caret и Linux/macOS. Caret пока статический, без blink timer.

Следующий шаг:

- Отдельно стабилизировать восстановление пустого Windows clipboard, затем перейти к этапу 3.

### 2026-11-25 — этап 2.5, mouse interaction

Сделано:

- Добавлены bubble `UIElement.pointerMove`, `Window.dispatchPointerMove()` и маршрутизация SDL `DUI_EVENT_POINTER_MOVE`; SDL mouse buttons преобразуются в `PointerButton`.
- `Window` поддерживает backend-independent pointer capture/release: move/up направляются захваченному контролу даже за его границами; primary up автоматически освобождает capture.
- Primary click в `TextBox` получает UTF-16 offset через `TextLayout.hitTest()`, устанавливает caret и начинает selection drag с сохранением anchor. Hit test не оставляет caret внутри surrogate pair.
- Pointer capture освобождается при primary up, focus loss и unmount; клик очищает composition без изменения подтверждённого текста.
- Добавлены 8 тестов `test/text_mouse_interaction_test.dart`; TextBox smoke теперь проверяет native hit test, captured drag за пределами поля и установку caret кликом.
- C ABI и C++ не изменялись.

Проверено:

- `dart format lib example test` — изменений после форматирования нет; `dart analyze` — без замечаний.
- `dart test` — все 84 теста проходят, включая clipboard ABI-тест.
- Полный bootstrap с `--textbox --smoke --diagnostics` — успешно: Paragraph smoke `width=124.945, height=21`; TextBox smoke 3 кадра, 4 renderFrame и 4 present при scale 2.0.

Не реализовано / не проверено:

- Двойной клик для выделения слова отложен как необязательная часть этапа.
- Обычные visual selection/caret и clipping длинного текста остаются открытыми дефектами.
- Физическая мышь в интерактивном примере вручную, Linux и macOS не проверялись; native smoke использует программную dispatch-последовательность.

Следующий шаг:

- Исправить clipping текста и добавить видимые обычные selection/caret в `TextBox`.

### 2026-11-25 — этап 2.4, IME composition

Сделано:

- `SDL_EVENT_TEXT_EDITING` добавлен в C ABI, Dart FFI и SDL host; composition start/length преобразуются из UTF-8 byte offsets в UTF-16, `DuiEvent` увеличен до 72 байт.
- Добавлены `TextEditingEventArgs`, bubble-событие `UIElement.textEditing` и маршрутизация через `Window.dispatchTextEditing()` в focused control.
- `TextBox` хранит composition text/range отдельно от подтверждённого `TextBuffer`; composition рисуется через кэшированный `TextLayout` с подчёркиванием и подсветкой активного range.
- До подтверждения `text`, `TextBuffer` и two-way binding не изменяются; commit через text input использует обычную вставку/замену selection. Пустой editing event, focus loss, unmount и распознанные editing commands очищают composition.
- Добавлены `test/text_composition_test.dart` с пятью тестами и composition-кадр в TextBox smoke; обновлён ABI layout test.

Проверено:

- `dart format lib example test` и `dart analyze` — без замечаний.
- `dart test` — все 76 тестов проходят, включая ранее нестабильный clipboard ABI-тест.
- Native library пересобрана после изменения C ABI.
- Полный bootstrap с `--textbox --smoke --diagnostics` — успешно: Paragraph smoke `width=124.945, height=21`; TextBox smoke рисует 3 кадра, подтверждает `Smoke か😀`, 4 renderFrame и 4 present при scale 2.0.

Не работает / не проверено:

- Реальные системные IME для русского, китайского/японского ввода и emoji вручную не проверялись; Linux и macOS не проверялись.
- Длинный текст по-прежнему может рисоваться за границами `TextBox`; обычные visual selection/caret пока не видны.
- Ранее наблюдавшийся сбой восстановления пустого Windows clipboard в последнем полном запуске не воспроизвёлся; отдельная стабилизация cleanup не выполнялась.

Следующий шаг:

- Этап 2.5: mouse selection и caret positioning через `TextLayout`.

### 2026-11-25 — пример для проверки TextBox

Сделано:

- Добавлен `example/native_textbox.dart`: bound editor с live preview, Unicode и пустое поле, подсказки клавиатурных и clipboard-команд.
- `TextBox` получает focus по pointer down, поэтому кликом можно переключаться между полями; caret positioning по тексту не добавлялся.
- В bootstrap добавлены `--textbox` и совместимый `--smoke`; smoke проверяет Select All, ввод, Home, Shift+Right и two-way binding.
- Добавлен unit-тест focus по клику.

Проверено:

- `dart analyze` — без замечаний.
- TextBox smoke напрямую и через `python tools/bootstrap_native.py --textbox --smoke --diagnostics` — успешно, 3 кадра, 4 renderFrame и 4 present.
- `python -m unittest test/bootstrap_native_test.py -v` — 2 теста проходят.
- Полный `dart test` — 70 из 71 тестов проходят; новый pointer-focus тест успешен.

Не работает / не проверено:

- Clipboard ABI-тест завершается ошибкой `Couldn't open clipboard` при восстановлении пустого прежнего значения после успешного round-trip; требуется отдельная стабилизация очистки/восстановления Windows clipboard.
- Ручной ввод с физической клавиатуры, clipboard через реальные shortcuts, IME и Linux/macOS.

Следующий шаг:

- Этап 2.4: IME composition; отдельно стабилизировать clipboard cleanup test.

### 2026-11-25 — этап 2.3, клавиатурные команды и clipboard

Сделано:

- `KeyEventArgs` и `Window.dispatchKeyDown()` передают Shift/Ctrl/Cmd; native `DuiEvent` получил modifiers, а SDL host маппит editing key codes в команды.
- `TextBuffer` поддерживает Left/Right, Home/End, Shift selection и Ctrl/Cmd word navigation без разрыва surrogate pairs; обычные стрелки сворачивают selection к краю.
- `TextBox` обрабатывает Backspace/Delete, Select All и Copy/Cut/Paste через routed key-down; Unicode-ввод остаётся на `SDL_EVENT_TEXT_INPUT`.
- Добавлен backend-independent `ClipboardHandler`; `SdlSkiaHost` назначает и очищает его вместе с text input lifecycle.
- В C ABI/C++/Dart FFI добавлены clipboard set/get/free; SDL-строка всегда освобождается, пустой clipboard не удаляет selection.
- Добавлены `test/text_editing_commands_test.dart` и реальный Unicode clipboard ABI-тест с восстановлением прежнего значения.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — все 70 тестов проходят.
- Native library пересобрана после C ABI изменений; `sizeOf<DuiEventStruct>() == 64`.
- Полный bootstrap, Paragraph smoke (`width=124.945, height=21`) и native smoke — успешно, 3 кадра, 4 renderFrame и 4 present.
- `git diff --check` — ошибок нет; предупреждения Git относятся только к будущей нормализации LF в CRLF.

Не проверено:

- Физическая клавиатура и системные IME вручную; OS key events не синтезировались. Word navigation не является grapheme-cluster/полным Unicode word-break алгоритмом.
- Linux и macOS.

Следующий шаг:

- Этап 2.4: IME composition и `SDL_EVENT_TEXT_EDITING`.

### 2026-11-25 — этап 2.2, SDL text input lifecycle

Сделано:

- В C ABI и Dart FFI добавлены Start/Stop, запрос активного состояния и SetTextInputArea.
- C++ вызывает `SDL_StartTextInput`, `SDL_StopTextInput`, `SDL_TextInputActive` и `SDL_SetTextInputArea`.
- Input area и cursor преобразуются из logical UI units в SDL window units через displayScale/pixelDensity.
- Добавлен backend-independent `TextInputHandler`; `WindowHost` маршрутизирует lifecycle без SDL/Skia типов в контролах.
- `TextBox` запускает ввод при focus, останавливает при потере focus/unmount и обновляет area/caret через `TextLayout` при layout, текстовых и selection изменениях.
- `SdlSkiaHost` закрывает UI и останавливает ввод до уничтожения native window; C++ destroy дополнительно останавливает активный text input.
- Добавлены fake-host lifecycle тесты, null ABI checks и реальные SDL integration tests.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — все 60 тестов проходят, включая 7 новых lifecycle/ABI проверок.
- Native library пересобрана после изменения C ABI.
- Полный bootstrap, Paragraph smoke и native smoke с diagnostics — успешно, 3 кадра.
- Windows: реальное SDL text input активируется при focus, деактивируется при смене focus и закрытии.

Не проверено:

- Ручная работа системных IME; composition events относятся к этапу 2.4.
- Linux и macOS.

Следующий шаг:

- Этап 2.3: клавиатурные команды редактирования и selection.

### 2026-11-25 — этап 2.1, модель текста и selection

Сделано:

- Добавлены независимые от rendering `TextBuffer` и `TextSelection` с `baseOffset`/`extentOffset` в UTF-16 code units.
- Реализованы вставка и замена selection, Backspace/Delete, move caret с расширением selection и Select All.
- Backspace/Delete не разрывают surrogate pair emoji; offsets проверяются, обратные explicit range отклоняются.
- Внешнее изменение текста ограничивает оба selection offsets новой длиной.
- `TextBox` использует `TextBuffer` через свойство `buffer` для text input, синхронизирует two-way binding и предоставляет команды редактирования вне render logic.
- Модель и файл названы по аналогии с GTK TextBuffer: `text_buffer.dart`; прежние имена `TextEditingController` и `editingController` удалены.
- Исправлено shadowing параметра `text` в callback buffer, которое препятствовало записи результата редактирования в binding.
- C ABI и C++ не изменялись.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — все 53 теста проходят, включая 12 новых тестов модели, Unicode deletion, диапазонов, routed input и binding integration.

Не реализовано в этом шаге:

- Клавиатурные key bindings, SDL text input lifecycle, IME, clipboard, mouse interaction и отрисовка caret/selection.
- Grapheme-cluster навигация: offsets и удаление работают на уровне UTF-16 code units/code points.

Следующий шаг:

- Этап 2.2: SDL text input lifecycle и обновление text input area.

### 2026-11-25 — этап 1.5, Unicode/HiDPI-матрица и text gallery

Сделано:

- Добавлены 10 native text layout тестов для ASCII, кириллицы, emoji, CJK, Arabic, Hebrew, multiline, пустой и очень длинной строки, а также масштабов 1.0, 1.25, 1.5 и 2.0.
- Проверяются конечные metrics, ограничение ширины, hit test, caret, selection и стабильность logical metrics между масштабами с допуском 0.51.
- Исправлена ширина пустой строки: вместо отрицательного sentinel `SkParagraph::getLongestLine()` теперь возвращается 0.
- В selection-проверках учтён небольшой glyph overhang tight boxes за advance width; ограничение ширины самого layout не ослаблено.
- Добавлены интерактивная `example/native_text_gallery.dart` и её автоматический трёхкадровый smoke-режим.
- В bootstrap добавлены команды `--text-gallery` и `--text-gallery --smoke`; прежние `--run` и `--smoke` сохранены.
- C ABI не изменялся; native library пересобрана после исправления C++ measurement.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — все 41 теста проходят.
- `python -m unittest test/bootstrap_native_test.py -v` — 2 теста проходят.
- Полный bootstrap с Paragraph smoke и `--text-gallery --smoke --diagnostics` — успешно: gallery рисует 3 кадра, displayScale 2.0, logical 960×800, physical 1920×1600, 4 renderFrame и 4 present.
- Исходный `native_smoke.dart` с собранной библиотекой — успешно, 3 кадра.

Не проверено:

- Ручной визуальный контроль clipping на мониторах с разными масштабами; автоматические metrics/geometry-тесты и smoke его не заменяют.
- Linux и macOS.

Следующий шаг:

- Этап 2: TextBox input/IME/selection/clipboard; отдельной задачей остаётся кроссплатформенная проверка этапа 1.2.

### 2026-11-25 — этап 1.4, TextBlock через TextLayout

Сделано:

- Добавлены `NativeTextLayoutFactory`/`NativeTextLayout` поверх C ABI и SkParagraph с идемпотентным disposal и проверками операций после dispose.
- Добавлены deterministic `HeadlessTextLayoutFactory`/`HeadlessTextLayout` для unit-тестов, включая measurement, hit test, caret и selection geometry.
- `WindowHost` предоставляет `TextLayoutFactory` и display scale; `SdlSkiaHost` подключает native factory к `Window`.
- `TextBlock` использует единый `TextLayout` для measurement и drawing, передаёт цвет только при paint и освобождает layout при замене или unmount.
- Cache key включает text, fontSize, maxWidth, scale, alignment и identity factory; неизменённые параметры и color не пересоздают layout.
- Исправлено обновление binding внутри `StackPanel`: `invalidateMeasure()` теперь распространяется вверх по retained-дереву.
- C ABI и C++ на этом этапе не изменялись.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — 31 тест проходит, включая cache reuse/invalidation, disposal, headless geometry, native TextBlock measurement/wrapping/drawing и обновление binding.
- `python -m unittest test/bootstrap_native_test.py -v` — 2 теста проходят.
- Paragraph smoke — успешно; native smoke с diagnostics и SkParagraph TextBlock — успешно, 4 renderFrame и 4 present.

Следующий шаг:

- Этап 1.5: расширить матрицу текстовых тестов и проверить разные displayScale.

### 2026-11-25 — этап 1.3, native text handles

Сделано:

- В C ABI добавлены opaque `DuiTextLayout` и операции create/destroy, measure, draw, hit test, caret rect и selection rects.
- Входной `DuiTextLayoutOptions` принимает UTF-8 text/font family с явными byte lengths; результаты возвращаются через caller-owned structs с `struct_size`.
- Selection rects используют двухфазный протокол count/fill без возврата указателей на временные C++-данные.
- Все новые C ABI entry points перехватывают C++ exceptions; ошибки доступны через `dui_last_error_message()`.
- Добавлены проверка UTF-8 и преобразование UTF-16 offsets в UTF-8 для caret/selection; hit test учитывает актуальное UTF-16 поведение SkParagraph editing API.
- Добавлены Dart FFI structs, typedefs, lookups и вызовы, включая scale-aware measurement/drawing.
- `TextBlock` намеренно не изменялся; его перевод относится к этапу 1.4.

Проверено:

- Полный bootstrap и пересборка `dui_native.dll` — успешно.
- `dart analyze` — без замечаний.
- `dart test` — 27 тестов проходят, включая ASCII, кириллицу, emoji, UTF-16 offsets, measurement, hit test, caret, selection и drawing в активный frame.
- `python -m unittest test/bootstrap_native_test.py -v` — 2 теста проходят.
- Paragraph smoke — успешно; native smoke с diagnostics — успешно, 4 renderFrame и 4 present.

Примечание:

- При запуске через `dart.exe` Skia сначала выводит предупреждение об отсутствии `icudtl.dat` рядом с executable, затем использует копию рядом с `dui_native.dll`; текстовые тесты проходят. Не изменять Dart SDK ради подавления этого предупреждения.

Следующий шаг:

- Этап 1.4: реализовать backend `TextLayout` поверх native handles и перевести `TextBlock` на него.

### 2026-11-25 — этап 1.2, SkParagraph и зависимости

Сделано:

- В GN args включены SkParagraph, SkShaper, SkUnicode, HarfBuzz и ICU.
- `build_skia()` всегда синхронизирует зависимости, применяет GN args и собирает `skia skparagraph`, не завершаясь преждевременно при наличии старой `skia.lib`.
- В CMake и bootstrap зафиксированы библиотеки `skia`, `skparagraph`, `skshaper`, `skunicode_core`, `skunicode_icu`, `harfbuzz` и `icu`.
- `icudtl.dat` копируется в `native/build/bin` после сборки.
- Добавлен автоматически запускаемый `dui_paragraph_smoke`: создаёт Paragraph для `ASCII, кириллица`, выполняет `layout(240)` и проверяет положительные width/height.
- Добавлены Windows DirectWrite, macOS CoreText и Linux FontConfig/FreeType font manager/scanner.

Проверено:

- Полный `python tools/bootstrap_native.py` в настроенном native окружении — успешно, включая Skia/SkParagraph и `dui_native.dll`.
- `dui_paragraph_smoke` на Windows — `SkParagraph smoke passed: width=124.945, height=21`.
- `dart analyze` — без замечаний.
- `dart test` — 24 теста проходят.
- `python -m unittest test/bootstrap_native_test.py -v` — 2 теста проходят.
- Native smoke с diagnostics — успешно: scale 2.0, logical 320×200, physical 640×400, 4 renderFrame и 4 present.

Не проверено:

- Реальные сборка и Paragraph smoke на Linux и macOS; общий кроссплатформенный критерий этапа 1.2 пока не подтверждён.

Следующий шаг:

- Этап 1.3: добавить opaque native text handles в C ABI.

### 2026-11-25 — этап 1.1, контракт TextLayout

Сделано:

- Добавлен публичный backend-independent `TextLayout` с measurement, draw, hit test, caret и selection geometry.
- Добавлены `TextLayoutFactory`, `TextPosition` и immutable `TextLayoutOptions`.
- Зафиксированы UTF-16 offsets, единоличное владение layout, идемпотентный `dispose()` и запрет операций после disposal.
- Полный cache key включает text, fontFamily, fontSize, maxWidth, scale и alignment.
- Skia, FFI и native handles не входят в публичный текстовый контракт.
- `TextBlock` и C ABI намеренно не изменялись; реализация отложена к этапам 1.3–1.4.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — 24 теста проходят, включая равенство и изменение всех компонентов cache key.

Следующий шаг:

- Этап 1.2: включить SkParagraph и необходимые зависимости в bootstrap.

### 2026-11-25 — этап 0.3, базовые C ABI-тесты

Сделано:

- Добавлен `test/native_abi_test.dart`, не использующий UI-контролы.
- Проверяются ABI version, повторные create/destroy host, null event/frame/metrics arguments и безопасный null destroy.
- В `dui_native.h` задокументированы однопоточная модель host/window и thread-local lifetime `last_error`.
- Исправлен `dui_window_begin_frame(nullptr)`: теперь устанавливается понятное `last_error`.
- Native library пересобрана после C++ изменения.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — 21 тест проходит.
- `python -m unittest test/bootstrap_native_test.py -v` — 2 теста проходят.
- Native smoke с diagnostics — успешно, 4 renderFrame и 4 present.

Следующий шаг:

- Этап 1.1: спроектировать `TextLayout` и ownership native handles.

### 2026-11-25 — этап 0.2, диагностические метрики

Сделано:

- В C ABI добавлены `DuiWindowMetrics` и `dui_window_get_metrics()` с `struct_size` и проверкой аргументов.
- Добавлены Dart FFI struct, typed binding, lookup и вызов метрик.
- `NativeWindowDiagnostics` показывает displayScale, pixelDensity, logical/physical size, renderFrame и present.
- Диагностика отключена по умолчанию и включается через `--diagnostics`; снимок печатается один раз, не каждый кадр.
- Обновлены native counter, smoke и bootstrap.
- Импорты приведены к актуальному имени пакета `duix`, package config обновлён после переноса.
- Добавлены тесты ABI layout и текстового представления диагностики.

Проверено:

- Native library пересобрана после изменения C ABI.
- `dart analyze` — без замечаний.
- `dart test` — 16 тестов проходят.
- `python tools/bootstrap_native.py --smoke --diagnostics` — успешно.
- Windows: displayScale 2.0, pixelDensity 1.0, logical 320×200, physical 640×400, renderFrame 4, present 4.

Следующий шаг:

- Этап 0.3: базовые ABI-тесты и документация потоковой модели.

### 2026-11-25 — исправление сборки после перемещения проекта

Сделано:

- Удалён устаревший `native/build` с абсолютными путями прежнего расположения.
- `bootstrap_native.py` теперь проверяет `CMAKE_CACHEFILE_DIR` и `CMAKE_HOME_DIRECTORY` перед настройкой SDL и native library.
- Build-каталог автоматически очищается только при несовпадении сохранённых и текущих путей.
- Добавлены Python unit-тесты для актуального и перемещённого CMake build-каталога.

Проверено:

- `python -m unittest test/bootstrap_native_test.py -v` — 2 теста проходят.
- Старый `native/build/CMakeCache.txt` удалён.
- Полная пересборка в текущем shell не запускалась: инструменты сборки не находятся в `PATH`.

Следующий шаг:

- Повторить `python tools/bootstrap_native.py --smoke` в настроенном native окружении.

### 2026-11-25 — этап 0.1, native smoke-режим

Сделано:

- Добавлен `example/native_smoke.dart`: создаёт host и окно, обрабатывает события, рисует 3 кадра и автоматически закрывает окно.
- Добавлена команда `python tools/bootstrap_native.py --smoke`.
- Освобождение window/host выполняется в `finally`; необработанные native errors завершают процесс с ненулевым кодом.
- C ABI и C++ не изменялись.

Проверено:

- Синтаксис `tools/bootstrap_native.py` — корректен.
- `python tools/bootstrap_native.py --help` — опция `--smoke` доступна.

Не проверено:

- `dart analyze` и `dart test`: Dart SDK не найден в текущем окружении.
- Реальный native smoke: CMake и Ninja не найдены, нативная библиотека не собрана.

Следующий шаг:

- Запустить `python tools/bootstrap_native.py --smoke` в настроенном окружении, затем перейти к этапу 0.2.

### 2026-11-25 — базовый framework и native backend

Сделано:

- Создан retained-mode Dart package.
- Добавлены свойства, bindings, routed events, layout и базовые контролы.
- Добавлены C ABI, Dart FFI, SDL3 и Skia CPU backend.
- Добавлен bootstrap нативных зависимостей.
- Исправлен чёрный фон через `Window.background`.
- Исправлен HiDPI: используется `SDL_GetWindowDisplayScale()`, а не pixel/window ratio.
- Преобразуются размеры окна и pointer coordinates в logical UI units.
- Нативный пример подтверждён пользователем как работающий.

Проверено:

- `dart analyze` — без замечаний.
- `dart test` — 14 тестов проходят.
- Нативный пример запускается и обновляет текст.
- HiDPI на 4K-дисплее работает корректно.

Следующий шаг:

- Этап 0.1: native smoke-режим, затем native text measurement.
