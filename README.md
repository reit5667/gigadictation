# GigaDictation

[Русская версия ниже](#gigadictation--по-русски)

A personal iPhone dictation app that runs entirely on the device. One tap on the
Action Button, an on-screen AssistiveTouch button or a Shortcut starts recording,
the next one stops it and puts the text on the clipboard. It can also add the text
as a new line to one note file, for example in your Obsidian vault.

This is a fork of [Open Dictation](https://github.com/yadaniyil/open-dictation)
(MIT). What it adds:

- **GigaAM v3** (Core ML) as the Russian speech model, with Parakeet v3 for English.
  Whisper stays available as an extra local model.
- **Fully local dictation**: the cloud transcription and text-rewriting paths are removed.
- **Notes file**: a dictation can also be appended as one line to a single file in a
  folder you pick, such as an Obsidian vault in iCloud Drive.

Models and code keep their original licenses; see ACKNOWLEDGEMENTS.md.

## Set up the buttons

The app does the work through one Shortcuts action, **Toggle GigaDictation**. The first
run starts listening, the next run stops and returns the text. Which button runs it is
up to you.

### 1. Clipboard shortcut

1. Open Shortcuts and create a shortcut named `GigaDictation`.
2. Add **Toggle GigaDictation**. Keep **Add to Notes File** off and **Open When Run** off.
   Set **Language** to **Russian (GigaAM)**, or leave **App setting** to use the model chosen
   in the app.
3. Add **If** (Toggle GigaDictation *has any value*) and inside it **Copy to Clipboard**
   with the output of Toggle GigaDictation.

### 2. Notes shortcut (Obsidian)

1. In the app open **Settings → Advanced → Notes file → Choose notes folder** and pick
   the folder that holds your note. In Obsidian this is a folder of your vault, for
   example in iCloud Drive. Set the file name, `Inbox.md` by default. It is created
   if it is missing.
2. Duplicate the shortcut above, name it `GigaDictation Notes`, turn **Add to Notes
   File** on and set **Language** to **English (Parakeet)**. Keep Copy to Clipboard if you
   also want the text on the clipboard.

Each dictation is added to the end of the file as one list item:

```
- [2026-12-13 14:05] Call the bank about the card
```

### How the two shortcuts combine

Each dictation gets two choices, made by two different runs of the shortcut:

- The shortcut that **starts** the recording decides the **language** (its Language setting).
- The shortcut that **stops** the recording decides **where the text goes** (its Add to Notes
  File setting).

With the two shortcuts above, a single tap is Russian and clipboard only, a double tap is
English and also the notes file. Every mix works:

| Start with | Stop with | Language | Text goes to |
| --- | --- | --- | --- |
| single tap | single tap | Russian | clipboard |
| single tap | double tap | Russian | clipboard and notes file |
| double tap | single tap | English | clipboard |
| double tap | double tap | English | clipboard and notes file |

When the text was added to your notes file, the Dynamic Island says "Copied and saved to
notes", and "Copied, not saved to notes" if the file could not be written.

While recording, the Dynamic Island and the Lock Screen tell you which language to speak
("Speak English" or "Говорите по-русски"), and a small **RU** or **EN** sits next to the
microphone.

Language only matters in the shortcut that starts the recording. It is ignored when a
shortcut stops it. If you want one language for everything, set both shortcuts to it.

### 3. Assign a button

- **Action Button:** Settings → Action Button → Shortcut → `GigaDictation`.
- **AssistiveTouch (on-screen button):** Settings → Accessibility → Touch →
  AssistiveTouch → Custom Actions. Set **Single-Tap** to `GigaDictation` and
  **Double-Tap** to `GigaDictation Notes`. See the table above for what each start and stop
  does. With both taps assigned, iOS waits a moment after the first tap to see if a second one
  follows, so a start by single tap is slightly delayed.
- Any other way to run a shortcut works too, such as Back Tap or Control Center.

## Run it on your own iPhone

There is no App Store build. You install it yourself with Xcode. A free Apple
Account is enough, but then the app expires after 7 days and has to be installed
again from Xcode. A paid Apple Developer account lasts a year.

You need a Mac with Xcode 27 or newer, an iPhone on iOS 26 or newer, and
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

1. Clone the repository.
2. Copy `Config/Local.example.xcconfig` to `Config/Local.xcconfig` and put your Apple
   team id in it. The file is not in git.
3. Choose your own bundle identifier prefix. Apple ties an identifier to one developer
   account, so `com.vsharavin` cannot be signed by anyone else. One command replaces it
   everywhere:

   ```sh
   scripts/set-bundle-prefix.sh com.yourname
   ```

4. Generate the Xcode project:

   ```sh
   xcodegen generate
   ```

5. Open the generated `.xcodeproj`, select your iPhone and press Run. The first time,
   turn on Developer Mode on the phone (Settings → Privacy & Security) and trust your
   developer profile.
6. Allow the microphone and Live Activities. The speech models download on first use,
   over Wi-Fi. For a fully offline install, `scripts/stage-offline-models.py` bundles
   them into the app.

The simulator works for the interface and the tests, but dictation is meant for a real
iPhone.

## Let an AI agent build it for you

If you would rather not follow the steps yourself, open this repository in a coding agent
that can run commands on your Mac (for example Claude Code or Codex) and paste the prompt
below. The agent does the setup and the build. It will stop and ask you for the few things
only you can do: sign in to Xcode, switch on Developer Mode, and trust the app on the phone.
An agent can make mistakes, especially the first time the app is signed, so read what it
asks you to approve.

```text
Build and install the iPhone app in this repository (GigaDictation) on my iPhone.
Answer me in my language. Read README.md first, then do the steps in "Run it on your own
iPhone". Work through the terminal and do not ask me to do what you can do yourself.

1. Check that this is a Mac with Xcode 27 or newer, and install XcodeGen with Homebrew if it is
   missing. Tell me if Xcode or Homebrew is not installed.
2. Ask me for my bundle prefix, for example com.myname, then run
   scripts/set-bundle-prefix.sh <prefix>.
3. Find my Apple team id (Xcode must be signed in with my Apple Account; if it is not, stop and
   ask me to sign in under Xcode > Settings > Accounts). If you cannot find it, ask me for it.
   Create Config/Local.xcconfig from Config/Local.example.xcconfig with that team id. Never
   commit this file.
4. Run `xcodegen generate`.
5. Run the tests on a simulator, then build for my iPhone with xcodebuild and
   -allowProvisioningUpdates, and install it with `xcrun devicectl`. The iPhone must be
   connected by cable or paired over Wi-Fi, unlocked, and in Developer Mode. If it is not, tell me
   exactly what to do on the phone and wait.
6. Launch the app and tell me what to do next on the phone: allow the microphone and Live
   Activities, wait for the speech model to download, then follow "Set up the buttons" in the
   README to make the shortcuts.

Rules: never enter or ask for my Apple ID password, never push anything to git, and do not
change anything outside this folder except installing XcodeGen. If a step fails, show me the
error and propose a fix before trying something else.
```

## Limits

- **No automatic typing into other apps.** iOS lets only a custom keyboard do that, and
  this project deliberately has no third keyboard: you keep your usual ones. The text lands
  on the clipboard (and in your notes file if you want), and you paste it yourself.

## Notes

- Your notes folder is picked through the system file picker, so the app only reaches
  the folder you chose.
- A note file kept in iCloud Drive syncs to Obsidian on your other devices the way
  any file does, with the usual iCloud delay.

---

# GigaDictation — по-русски

Личное приложение для iPhone: диктовка, которая целиком работает на самом телефоне. Одно
нажатие на Action Button, на экранную кнопку AssistiveTouch или на Команду запускает запись,
следующее останавливает её и кладёт текст в буфер обмена. Ещё текст можно добавлять новой
строкой в один файл заметок, например в хранилище Obsidian.

Это форк [Open Dictation](https://github.com/yadaniyil/open-dictation) (MIT). Что добавлено:

- **GigaAM v3** (Core ML) как модель для русского языка, Parakeet v3 для английского.
  Whisper остаётся дополнительной локальной моделью.
- **Всё локально**: облачное распознавание и облачная обработка текста удалены.
- **Файл заметок**: диктовку можно дописывать одной строкой в один файл в выбранной папке,
  например в хранилище Obsidian в iCloud Drive.

Модели и код сохраняют свои исходные лицензии, см. ACKNOWLEDGEMENTS.md.

## Настройка кнопок

Всю работу делает одно действие в Командах — **Toggle GigaDictation**. Первый запуск начинает
запись, следующий останавливает и возвращает текст. Какая кнопка его запускает, решаете вы.

### 1. Команда для буфера обмена

1. Откройте «Команды» и создайте команду `GigaDictation`.
2. Добавьте **Toggle GigaDictation**. **Add to Notes File** и «Открыть при запуске» выключены.
   В **Language** выберите **Russian (GigaAM)** или оставьте **App setting**, тогда будет
   модель, выбранная в приложении.
3. Добавьте **Если** («Toggle GigaDictation» *есть любое значение*), а внутри него
   **Скопировать в буфер обмена** с выходом «Toggle GigaDictation».

### 2. Команда для заметок (Obsidian)

1. В приложении откройте **Настройки → Advanced → Notes file → Choose notes folder** и выберите
   папку, где лежит ваш файл. В Obsidian это папка вашего хранилища, например в iCloud Drive.
   Задайте имя файла, по умолчанию `Inbox.md`. Если файла нет, он создаётся.
2. Продублируйте команду выше, назовите её `GigaDictation Notes`, включите **Add to Notes File**
   и в **Language** выберите **English (Parakeet)**. Копирование в буфер можно оставить,
   если нужно и оно.

Каждая диктовка дописывается в конец файла одним пунктом списка:

```
- [2026-12-13 14:05] Позвонить в банк по поводу карты
```

### Как сочетаются две Команды

У каждой диктовки два выбора, и делают их два разных запуска:

- Команда, которая **начинает** запись, выбирает **язык** (её настройка Language).
- Команда, которая **останавливает** запись, выбирает, **куда пойдёт текст** (её настройка
  Add to Notes File).

С двумя Командами выше одно касание — русский и только буфер, двойное — английский и ещё
файл заметок. Работают любые сочетания:

| Начать | Остановить | Язык | Текст попадает в |
| --- | --- | --- | --- |
| одно касание | одно касание | русский | буфер |
| одно касание | двойное касание | русский | буфер и файл заметок |
| двойное касание | одно касание | английский | буфер |
| двойное касание | двойное касание | английский | буфер и файл заметок |

Когда текст добавлен в файл заметок, Dynamic Island пишет «Copied and saved to notes», а если
файл записать не удалось, — «Copied, not saved to notes».

Во время записи Dynamic Island и экран блокировки подсказывают, на каком языке говорить
(«Говорите по-русски» или «Speak English»), а рядом с микрофоном стоит метка **RU** или **EN**.

Настройка Language важна только у той Команды, которая начинает запись, при остановке она
игнорируется. Если нужен один язык для всего, выберите его в обеих Командах.

### 3. Назначить кнопку

- **Action Button:** Настройки → Action Button → Команда → `GigaDictation`.
- **AssistiveTouch (экранная кнопка):** Настройки → Универсальный доступ → Касание →
  AssistiveTouch → Свои действия. **Одно касание** — `GigaDictation`, **Двойное касание** —
  `GigaDictation Notes`. Что делает каждое начало и остановка, смотрите в таблице выше.
  Когда назначены оба касания, iOS после первого ненадолго ждёт второго, поэтому старт одним
  касанием чуть задерживается.
- Подойдёт и любой другой способ запуска Команды, например Back Tap или Пункт управления.

## Запуск на своём iPhone

Версии из App Store нет, приложение ставится через Xcode. Хватит бесплатного Apple Account, но
тогда приложение перестаёт работать через 7 дней, и его нужно поставить заново из Xcode.
Платный аккаунт разработчика держит сборку год.

Нужны Mac с Xcode 27 или новее, iPhone с iOS 26 или новее и
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

1. Склонируйте репозиторий.
2. Скопируйте `Config/Local.example.xcconfig` в `Config/Local.xcconfig` и впишите идентификатор
   вашей команды Apple. В git этот файл не попадает.
3. Задайте свой префикс идентификаторов приложения. Apple привязывает идентификатор к одному
   аккаунту разработчика, поэтому `com.vsharavin` чужим аккаунтом не подписать. Одна команда
   заменяет его везде:

   ```sh
   scripts/set-bundle-prefix.sh com.yourname
   ```

4. Сгенерируйте проект:

   ```sh
   xcodegen generate
   ```

5. Откройте созданный `.xcodeproj`, выберите свой iPhone и нажмите Run. В первый раз включите на
   телефоне режим разработчика (Настройки → Конфиденциальность и безопасность) и доверьте профиль.
6. Разрешите микрофон и Live Activities. Модели скачиваются при первом использовании, лучше по
   Wi-Fi. Для установки без сети `scripts/stage-offline-models.py` вкладывает их в приложение.

Симулятор подходит для интерфейса и тестов, но диктовка рассчитана на настоящий iPhone.

## Пусть соберёт нейронка

Если не хотите разбираться сами, откройте этот репозиторий в агенте, который умеет выполнять
команды на вашем Mac (например Claude Code или Codex), и вставьте промпт ниже. Агент сам
настроит и соберёт приложение. На шагах, которые можете сделать только вы, он остановится и
попросит: войти в Apple Account в Xcode, включить режим разработчика и доверить приложение на
телефоне. Агент может ошибиться, особенно при первой подписи, поэтому читайте, что он просит
подтвердить.

```text
Build and install the iPhone app in this repository (GigaDictation) on my iPhone.
Answer me in my language. Read README.md first, then do the steps in "Run it on your own
iPhone". Work through the terminal and do not ask me to do what you can do yourself.

1. Check that this is a Mac with Xcode 27 or newer, and install XcodeGen with Homebrew if it is
   missing. Tell me if Xcode or Homebrew is not installed.
2. Ask me for my bundle prefix, for example com.myname, then run
   scripts/set-bundle-prefix.sh <prefix>.
3. Find my Apple team id (Xcode must be signed in with my Apple Account; if it is not, stop and
   ask me to sign in under Xcode > Settings > Accounts). If you cannot find it, ask me for it.
   Create Config/Local.xcconfig from Config/Local.example.xcconfig with that team id. Never
   commit this file.
4. Run `xcodegen generate`.
5. Run the tests on a simulator, then build for my iPhone with xcodebuild and
   -allowProvisioningUpdates, and install it with `xcrun devicectl`. The iPhone must be
   connected by cable or paired over Wi-Fi, unlocked, and in Developer Mode. If it is not, tell me
   exactly what to do on the phone and wait.
6. Launch the app and tell me what to do next on the phone: allow the microphone and Live
   Activities, wait for the speech model to download, then follow "Set up the buttons" in the
   README to make the shortcuts.

Rules: never enter or ask for my Apple ID password, never push anything to git, and do not
change anything outside this folder except installing XcodeGen. If a step fails, show me the
error and propose a fix before trying something else.
```

## Ограничения

- **Текст сам в чужие приложения не вставляется.** В iOS это умеет только своя клавиатура, а у
  этого проекта сознательно нет третьей клавиатуры: остаются ваши привычные. Текст попадает
  в буфер обмена (и в файл заметок, если нужно), а вставляете вы его сами.

## Примечания

- Папка заметок выбирается через системное окно выбора файлов, поэтому приложение видит только
  выбранную папку.
- Файл заметок в iCloud Drive синхронизируется с Obsidian на других ваших устройствах, как любой
  файл, с обычной задержкой iCloud.
