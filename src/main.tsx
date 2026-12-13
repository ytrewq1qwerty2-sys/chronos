import {
  lazy,
  Suspense,
  useState,
  useEffect,
  useRef,
  type ReactNode,
} from "react";
import { createRoot } from "react-dom/client";
import {
  House,
  Library,
  Bookmark,
  Settings2,
  Play,
  Info,
  X,
  ChevronRight,
  ChevronLeft,
  Compass,
  Pause,
  Maximize,
  BookOpen,
  Volume2,
  VolumeX,
  SkipForward,
  SkipBack,
  Clock3,
  List,
  ArrowUpRight,
  Film,
  RotateCcw,
} from "lucide-react";
import { event as ep } from "./catalog";
import { ambient, listen, unlock, speak } from "./audio";
import "./style.css";

const { chapters, seconds } = ep,
  Stage = lazy(ep.load);
const span = seconds * 3,
  end = span * chapters.length;
const clock = (s: number) =>
  Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0");
function useStored<T>(key: string, initial: T) {
  const name = ep.id + "-" + key;
  const [value, set] = useState<T>(() => {
    try {
      return JSON.parse(localStorage.getItem(name) ?? "null") ?? initial;
    } catch {
      return initial;
    }
  });
  useEffect(() => {
    try {
      localStorage.setItem(name, JSON.stringify(value));
    } catch {}
  }, [value]);
  return [value, set] as const;
}
function icon(name: string, content: ReactNode, action: () => void) {
  return (
    <button className="circle" aria-label={name} title={name} onClick={action}>
      {content}
    </button>
  );
}
function Sheet({
  children,
  close,
  back,
}: {
  children: ReactNode;
  close: () => void;
  back?: () => void;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    ref.current?.showModal();
  }, []);
  return (
    <dialog
      ref={ref}
      onCancel={close}
      onClick={(e) => {
        if (e.target === ref.current) close();
      }}
    >
      <section>
        <div className="bar">
          {back && icon("Назад", <ChevronLeft />, back)}
          <b>CHRONOS</b>
          {icon("Закрыть", <X />, close)}
        </div>
        {children}
      </section>
    </dialog>
  );
}
function App() {
  const [page, show] = useState(""),
    [detail, select] = useState(-1),
    [inside, enter] = useState(false),
    [ready, loaded] = useState(false);
  const [saved, save] = useStored<number[]>("saved", []),
    [progress, store] = useStored("time", 0);
  const [prefs, setPrefs] = useStored("settings", {
    quality: "Авто",
    theme: "Тёмная",
    voice: 0.95,
    sound: 0.65,
    subs: true,
  });
  const [time, tick] = useState(progress),
    [playing, play] = useState(false),
    [speed, rate] = useState(1),
    [free, roam] = useState(false),
    [muted, mute] = useState(false),
    [hidden, hide] = useState(false),
    [silent, failed] = useState(false);
  const [seekId, reset] = useState(0);
  const timer = useRef(0);
  const index = Math.min(chapters.length - 1, Math.floor(time / span)),
    chapter = chapters[index],
    line = Math.min(chapters.length * 3 - 1, Math.floor(time / seconds));
  const running = inside && ready && playing && !page && !free && time < end;
  const high =
    prefs.quality === "Высокое" ||
    (prefs.quality === "Авто" &&
      navigator.hardwareConcurrency >= 6 &&
      !matchMedia("(pointer:coarse)").matches);
  function wake() {
    hide(false);
    clearTimeout(timer.current);
    timer.current = window.setTimeout(() => hide(true), 4500);
  }
  function seek(n: number) {
    tick(Math.max(0, Math.min(end, n)));
    reset((s) => s + 1);
    wake();
  }
  function close() {
    show("");
    select(-1);
    wake();
  }
  function start(at: number) {
    unlock();
    close();
    seek(at);
    enter(true);
    play(true);
    roam(false);
  }
  function leave() {
    close();
    store(time);
    play(false);
    enter(false);
    loaded(false);
    if (document.fullscreenElement) void document.exitFullscreen();
  }
  function toggle() {
    unlock();
    if (time >= end) seek(0);
    play(free || !playing || time >= end);
    roam(false);
    wake();
  }
  function point(i: number) {
    select(i);
    show("Архив");
  }
  function bookmark(i: number) {
    return icon(
      saved.includes(i) ? "Убрать из сохранённых" : "Сохранить",
      <Bookmark fill={saved.includes(i) ? "currentColor" : "none"} />,
      () =>
        save(saved.includes(i) ? saved.filter((n) => n !== i) : [...saved, i]),
    );
  }
  useEffect(() => {
    if (!running) return;
    let last = performance.now();
    const id = setInterval(() => {
      const now = performance.now();
      const dt = (now - last) / 1000;
      last = now;
      tick((t) => Math.min(end, t + dt * speed));
    }, 50);
    return () => clearInterval(id);
  }, [running, speed, seekId]);
  useEffect(() => {
    if (inside) store(Math.floor(time));
  }, [inside, Math.floor(time)]);
  useEffect(() => {
    if (running && !muted)
      return speak(
        line,
        time - line * seconds,
        speed,
        prefs.voice,
        () => failed(true),
        chapters.length * 3,
      );
  }, [running, line, speed, muted, prefs.voice, seekId]);
  useEffect(() => {
    ambient(
      inside && ready && !page && !muted && (free || running) ? prefs.sound : 0,
    );
  }, [running, inside, ready, page, muted, free, prefs.sound]);
  useEffect(() => {
    function key(e: KeyboardEvent) {
      if (page || !inside || e.target instanceof HTMLInputElement) return;
      if (e.code === "Escape") leave();
      if (e.code === "Space" && !(e.target instanceof HTMLButtonElement)) {
        e.preventDefault();
        toggle();
      }
      if (e.code === "ArrowLeft") seek(time - 10);
      if (e.code === "ArrowRight") seek(time + 10);
    }
    function visibility() {
      if (document.hidden) {
        play(false);
        ambient(0);
      } else if (inside && free && !muted && !page) ambient(prefs.sound);
    }
    window.addEventListener("keydown", key);
    document.addEventListener("visibilitychange", visibility);
    return () => {
      window.removeEventListener("keydown", key);
      document.removeEventListener("visibilitychange", visibility);
    };
  });
  const item = chapters[detail];
  function listing() {
    return chapters.map((c, i) =>
      page === "Сохранённое" && !saved.includes(i) ? null : (
        <button
          key={i}
          className="entry"
          onClick={() => {
            if (page === "Главы") {
              close();
              seek(i * span);
              roam(false);
              play(true);
            } else select(i);
          }}
        >
          <img src={c.image} alt="" />
          <span>
            <small>{c.date}</small>
            {c.title}
          </span>
          <ChevronRight />
        </button>
      ),
    );
  }
  const resume = progress > 0 && progress < end;
  const about = (
    <>
      <img className="banner" src={ep.cover} alt="Иллюстрация мемориала" />
      <h1>{ep.title}</h1>
      <small>
        {ep.place} · {ep.date} · {clock(end)}
      </small>
      <p>{ep.description}</p>
      <p className="warning">
        В рассказе упоминается гибель детей. Сцен пожара нет.
      </p>
      <button className="primary" onClick={() => start(0)}>
        <Play fill="currentColor" />
        Начать реконструкцию
      </button>
      <h3>О реконструкции</h3>
      <p>{ep.accuracy}</p>
      <h3>Главы и источники</h3>
      {listing()}
    </>
  );
  return (
    <main
      className={prefs.theme === "Светлая" ? "light" : ""}
      onClickCapture={(e) => {
        if ((e.target as Element).closest("button")) navigator.vibrate?.(6);
      }}
    >
      {!inside ? (
        <div
          className="home"
          style={
            {
              "--cover":
                "url(" + new URL(ep.cover, document.baseURI).href + ")",
            } as React.CSSProperties
          }
        >
          <header>
            <div className="brand">
              <img src="mark.svg" alt="" />
              CHRONOS
            </div>
            <nav>
              {["Главная", "Библиотека", "Архив", "Сохранённое"].map((n, i) => (
                <button
                  key={n}
                  className={(!page && !i) || page === n ? "chosen" : ""}
                  onClick={() =>
                    i
                      ? show(n)
                      : window.scrollTo({ top: 0, behavior: "smooth" })
                  }
                >
                  {[<House />, <Library />, <BookOpen />, <Bookmark />][i]}
                  {n}
                </button>
              ))}
            </nav>
            {icon("Настройки", <Settings2 />, () => show("Настройки"))}
          </header>
          <article>
            <div className="eyebrow">
              {ep.place} <i /> {ep.date}
            </div>
            <h1>{ep.title}</h1>
            <div className="meta">
              <Clock3 />
              {clock(end)}
              <i />
              {chapters.length} главы
              <i />
              3D-реконструкция
            </div>
            <p>{ep.description}</p>
            <div className="actions">
              <button
                className="primary"
                onClick={() => start(resume ? progress : 0)}
              >
                <Play fill="currentColor" />
                {resume ? "Продолжить · " + clock(progress) : "Погрузиться"}
              </button>
              <button className="more" onClick={() => show("О событии")}>
                <Info />
                Подробнее
              </button>
            </div>
          </article>
          <footer>
            <span>Главы</span>
            <button onClick={() => show("Архив")}>
              Открыть архив <ChevronRight />
            </button>
          </footer>
          <div className="rail">
            {chapters.map((c, i) => (
              <button key={i} onClick={() => start(i * span)}>
                <small>
                  0{i + 1}　{clock(i * span)}
                </small>
                {c.title}
              </button>
            ))}
          </div>
        </div>
      ) : (
        <div className="player" onPointerDown={wake} onPointerMove={wake}>
          <Suspense fallback={<p>Загружаем реконструкцию…</p>}>
            <Stage
              chapter={index}
              progress={(time - index * span) / span}
              high={high}
              free={free}
              disabled={!!page}
              onReady={() => {
                loaded(true);
                wake();
              }}
              onActivity={wake}
              onFree={() => roam(true)}
              onView={listen}
              onPoint={point}
            />
          </Suspense>
          <div
            className={"hud " + (hidden && (running || free) ? "faded" : "")}
          >
            <div className="top">
              {icon("Выйти", <ChevronLeft />, leave)}
              <button className="glass" onClick={() => show("Главы")}>
                <List />
                {chapter.title}
              </button>
              {icon("Архив", <BookOpen />, () => show("Архив"))}
              {icon("Настройки", <Settings2 />, () => show("Настройки"))}
              {document.fullscreenEnabled &&
                icon(
                  "Во весь экран",
                  <Maximize />,
                  () =>
                    void (document.fullscreenElement
                      ? document.exitFullscreen()
                      : document.documentElement.requestFullscreen()),
                )}
            </div>
            {ready && (
              <div className="controls">
                <div className="mode">
                  <button
                    className="glass"
                    onClick={() => {
                      roam(!free);
                      wake();
                    }}
                  >
                    {free ? <Film /> : <Compass />}
                    {free ? "К рассказу" : "Свободная прогулка"}
                  </button>
                  <button className="glass" onClick={() => point(index)}>
                    Архив <ArrowUpRight />
                  </button>
                </div>
                <div className="timeline">
                  <small>{clock(time)}</small>
                  <input
                    type="range"
                    min="0"
                    max={end}
                    step=".1"
                    value={time}
                    aria-label="Время"
                    onChange={(e) => seek(+e.target.value)}
                  />
                  <small>{clock(end)}</small>
                </div>
                <div className="transport">
                  {icon("Скорость", speed + "×", () =>
                    rate(
                      speed === 1
                        ? 1.5
                        : speed === 1.5
                          ? 2
                          : speed === 2
                            ? 0.75
                            : 1,
                    ),
                  )}
                  {icon("Предыдущая глава", <SkipBack />, () =>
                    seek(
                      time - index * span > 3
                        ? index * span
                        : (index - 1) * span,
                    ),
                  )}
                  {icon(
                    running ? "Пауза" : "Воспроизвести",
                    running ? (
                      <Pause fill="currentColor" />
                    ) : time >= end ? (
                      <RotateCcw />
                    ) : (
                      <Play fill="currentColor" />
                    ),
                    toggle,
                  )}
                  {icon("Следующая глава", <SkipForward />, () =>
                    seek((index + 1) * span),
                  )}
                  {icon("Звук", muted ? <VolumeX /> : <Volume2 />, () =>
                    mute(!muted),
                  )}
                </div>
              </div>
            )}
          </div>
          {ready && !free && line % 3 === 2 && time < end && (
            <button className="insert" onClick={() => point(index)}>
              <img alt="" src={chapter.image} />
              {index === 1 ? "Указ о трауре" : "Архивное фото"}
              <ArrowUpRight />
            </button>
          )}
          {ready && !free && (prefs.subs || silent) && (
            <div className="subs">
              <span>
                {time >= end
                  ? "Памяти погибших в Кемерове"
                  : chapter.text[line % 3]}
              </span>
            </div>
          )}
        </div>
      )}
      {page && (
        <Sheet
          key={page + detail}
          close={close}
          back={item ? () => select(-1) : undefined}
        >
          {item ? (
            <>
              <div className="row">
                <h2>{item.title}</h2>
                {bookmark(detail)}
              </div>
              <small>{item.date}</small>
              <a href={item.image} target="_blank" rel="noreferrer">
                <img className="document" src={item.image} alt={item.title} />
              </a>
              <small>{item.credit}</small>
              <p>{item.article}</p>
              <button className="primary" onClick={() => start(detail * span)}>
                <Play />К главе в 3D
              </button>
              <h3>Источники</h3>
              {item.sources.map((s) => (
                <a key={s.url} href={s.url} target="_blank" rel="noreferrer">
                  {s.title} ↗
                </a>
              ))}
            </>
          ) : page === "О событии" ? (
            about
          ) : (
            <>
              <h2>{page}</h2>
              {page === "Библиотека" ? (
                about
              ) : page === "Настройки" ? (
                <>
                  {(["voice", "sound"] as const).map((k, i) => (
                    <label key={k}>
                      {i ? "Окружение" : "Рассказчик"}
                      <input
                        type="range"
                        min="0"
                        max="1"
                        step=".05"
                        value={prefs[k]}
                        onChange={(e) =>
                          setPrefs({ ...prefs, [k]: +e.target.value })
                        }
                      />
                    </label>
                  ))}
                  <label>
                    Субтитры
                    <input
                      type="checkbox"
                      checked={prefs.subs}
                      onChange={() => setPrefs({ ...prefs, subs: !prefs.subs })}
                    />
                  </label>
                  {(["quality", "theme"] as const).map((k, i) => (
                    <label key={k}>
                      {i ? "Тема чтения" : "Графика"}
                      <select
                        value={prefs[k]}
                        onChange={(e) =>
                          setPrefs({ ...prefs, [k]: e.target.value })
                        }
                      >
                        {(i
                          ? ["Тёмная", "Светлая"]
                          : ["Авто", "Высокое", "Экономное"]
                        ).map((o) => (
                          <option key={o}>{o}</option>
                        ))}
                      </select>
                    </label>
                  ))}
                  <h3>Управление</h3>
                  <p>
                    Проведите по сцене для обзора. В прогулке используйте
                    джойстик, WASD или геймпад. Нажмите на ⓘ у экспоната, чтобы
                    открыть архив. Пробел ставит рассказ на паузу, стрелки
                    перематывают на 10 секунд.
                  </p>
                  <h3>Установка</h3>
                  <p>
                    В Safari откройте «Поделиться» → «На экран Домой». В Chrome
                    выберите «Установить приложение» в меню браузера.
                  </p>
                  <a href="./credits.txt" target="_blank" rel="noreferrer">
                    Материалы и лицензии ↗
                  </a>
                </>
              ) : page === "Сохранённое" && !saved.length ? (
                <>
                  <p>
                    Нажмите на закладку в архивном материале, чтобы вернуться к
                    нему здесь.
                  </p>
                  <button className="primary" onClick={() => show("Архив")}>
                    Открыть архив
                  </button>
                </>
              ) : (
                listing()
              )}
            </>
          )}
        </Sheet>
      )}
    </main>
  );
}
createRoot(document.getElementById("root")!).render(<App />);
if (
  window.isSecureContext &&
  import.meta.env.PROD &&
  "serviceWorker" in navigator
)
  navigator.serviceWorker.register("./sw.js");
