import { useEffect, useRef, useState } from "react";
import * as THREE from "three";
import { createWorld } from "./world";
import { chapters } from "./episode";
import "./stage.css";

type Props = {
  chapter: number;
  progress: number;
  free: boolean;
  high: boolean;
  disabled?: boolean;
  onPoint: (index: number) => void;
  onFree: () => void;
  onReady: () => void;
  onActivity: () => void;
  onView: (x: number, z: number, yaw: number) => void;
};

function disposeScene(scene: THREE.Scene) {
  const textures = new Set<THREE.Texture>();
  scene.traverse((object) => {
    if (object instanceof THREE.Light) object.dispose();
    if (object instanceof THREE.InstancedMesh) object.dispose();
    if (
      object instanceof THREE.Mesh ||
      object instanceof THREE.Points ||
      object instanceof THREE.Line ||
      object instanceof THREE.Sprite
    ) {
      object.geometry.dispose();
      const materials = Array.isArray(object.material)
        ? object.material
        : [object.material];
      for (const material of materials) {
        for (const value of Object.values(material)) {
          if (value instanceof THREE.Texture) textures.add(value);
        }
        material.dispose();
      }
    }
  });
  if (scene.background instanceof THREE.Texture) textures.add(scene.background);
  textures.forEach((texture) => texture.dispose());
}

const loading = "Загружаем пространство…";
const restoring = "Восстанавливаем изображение…";
const movementKeys = new Set(["KeyW", "KeyS", "KeyA", "KeyD"]);

export default function Stage(props: Props) {
  const latest = useRef(props);
  const canvas = useRef<HTMLCanvasElement>(null);
  const joystick = useRef<HTMLDivElement>(null);
  const markers = useRef<HTMLDivElement>(null);
  const [message, setMessage] = useState(loading);
  const [retry, setRetry] = useState(0);
  const { high, free } = props;
  useEffect(() => {
    latest.current = props;
  });

  useEffect(() => {
    const screen = canvas.current!;
    const stick = joystick.current!;
    const pins = Array.from(markers.current!.children) as HTMLButtonElement[];
    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(60, 1, 0.045, 120);
    camera.rotation.order = "YXZ";
    const events = new AbortController();
    const { signal } = events;
    const keys = new Set<string>();
    const axis = new THREE.Vector2();
    const look = new THREE.Vector2();
    const reduceMotion = matchMedia("(prefers-reduced-motion: reduce)").matches;
    let renderer: THREE.WebGLRenderer | undefined;
    let observer: ResizeObserver | undefined;
    let lost = false;
    let frame = 0;
    let restoreTimeout = 0;
    let stickId = -1;
    let dragId = -1;
    let x = 0,
      y = 0;
    let dragged = false;

    function stopStick() {
      stickId = -1;
      axis.set(0, 0);
      stick.style.removeProperty("--stick-offset");
    }
    function clearInput() {
      keys.clear();
      dragId = -1;
      look.set(0, 0);
      stopStick();
    }
    function manual() {
      const current = latest.current;
      if (!current.free) current.onFree();
      current.onActivity();
    }
    window.addEventListener("blur", clearInput, { signal });
    window.addEventListener(
      "keydown",
      (e) => {
        if (
          latest.current.disabled ||
          !movementKeys.has(e.code) ||
          e.altKey ||
          e.ctrlKey ||
          e.metaKey ||
          e.target instanceof HTMLInputElement
        )
          return;
        keys.add(e.code);
        if (!e.repeat) manual();
      },
      { signal },
    );
    window.addEventListener("keyup", (e) => keys.delete(e.code), { signal });
    screen.addEventListener(
      "pointerdown",
      (e) => {
        if (latest.current.disabled || dragId !== -1 || e.button !== 0) return;
        screen.setPointerCapture(e.pointerId);
        dragId = e.pointerId;
        x = e.clientX;
        y = e.clientY;
        dragged = false;
        latest.current.onActivity();
      },
      { signal },
    );
    screen.addEventListener(
      "pointermove",
      (e) => {
        if (e.pointerId !== dragId || latest.current.disabled) return;
        const dx = e.clientX - x,
          dy = e.clientY - y;
        if (!dragged && Math.hypot(dx, dy) < 4) return;
        if (!dragged) manual();
        dragged = true;
        const speed = 2.3 / Math.max(360, screen.clientHeight);
        look.x -= dx * speed;
        look.y -= dy * speed;
        x = e.clientX;
        y = e.clientY;
      },
      { signal },
    );
    screen.addEventListener(
      "lostpointercapture",
      (e) => {
        if (e.pointerId === dragId) dragId = -1;
      },
      { signal },
    );
    function moveStick(e: PointerEvent) {
      if (e.pointerId !== stickId) return;
      const box = stick.getBoundingClientRect();
      const radius = box.width * 0.32;
      axis.set(
        e.clientX - box.left - box.width / 2,
        e.clientY - box.top - box.height / 2,
      );
      axis.clampLength(0, radius).divideScalar(radius);
      stick.style.setProperty(
        "--stick-offset",
        "translate(" + axis.x * radius + "px," + axis.y * radius + "px)",
      );
    }
    stick.addEventListener(
      "pointerdown",
      (e) => {
        if (latest.current.disabled || stickId !== -1) return;
        stick.setPointerCapture(e.pointerId);
        stickId = e.pointerId;
        moveStick(e);
        manual();
      },
      { signal },
    );
    stick.addEventListener("pointermove", moveStick, { signal });
    stick.addEventListener(
      "lostpointercapture",
      (e) => {
        if (e.pointerId === stickId) stopStick();
      },
      { signal },
    );
    screen.addEventListener(
      "webglcontextlost",
      (e) => {
        e.preventDefault();
        lost = true;
        clearInput();
        setMessage(restoring);
        restoreTimeout = window.setTimeout(
          () => setMessage("Графика недоступна"),
          8000,
        );
      },
      { signal },
    );
    screen.addEventListener(
      "webglcontextrestored",
      () => {
        lost = false;
        clearTimeout(restoreTimeout);
      },
      { signal },
    );

    async function start() {
      setMessage(loading);
      const gl = (renderer = new THREE.WebGLRenderer({
        canvas: screen,
        antialias: high,
        powerPreference: high ? "high-performance" : "default",
      }));
      gl.shadowMap.enabled = high;
      gl.shadowMap.type = THREE.PCFShadowMap;
      let resized = false;
      function resize() {
        const { clientWidth: w, clientHeight: h } = screen;
        if (!w || !h) return;
        gl.setPixelRatio(
          Math.min(
            window.devicePixelRatio,
            high ? 2 : 1.25,
            Math.sqrt((high ? 3000000 : 1250000) / (w * h)),
          ),
        );
        gl.setSize(w, h, false);
        camera.aspect = w / h;
        camera.updateProjectionMatrix();
        resized = true;
      }
      observer = new ResizeObserver(resize);
      observer.observe(screen);
      resize();
      const world = await createWorld(scene, high);
      if (signal.aborted) {
        disposeScene(scene);
        return;
      }
      let lastChapter = -1;
      let previous = performance.now();
      let elapsed = 0;
      let ready = false;
      let buttonDown = false;
      let pollGamepads = typeof navigator.getGamepads === "function";
      const position = camera.position;
      const rotation = camera.rotation;
      const projected = new THREE.Vector3();
      const direction = new THREE.Vector2();
      const key = (code: string) => Number(keys.has(code));
      const deadzone = (v = 0) => (Math.abs(v) > 0.16 ? v : 0);
      function draw(now: number) {
        const dt = Math.min(0.05, Math.max(0, (now - previous) / 1000));
        previous = now;
        if (lost || document.hidden) {
          frame = requestAnimationFrame(draw);
          return;
        }
        const { free, chapter, progress, onView, onReady, onPoint, disabled } =
          latest.current;
        if (disabled) {
          clearInput();
          if (ready && !resized && lastChapter === chapter) {
            frame = requestAnimationFrame(draw);
            return;
          }
        }
        const target = world.points[chapter];
        if (!free || lastChapter !== chapter) {
          const [vx, vy, vz] = world.views[chapter];
          const pan =
            free || reduceMotion ? 0 : -0.56 * Math.cos(Math.PI * progress);
          const angle = Math.atan2(vx - target.x, vz - target.z);
          const px = vx + pan * Math.cos(angle),
            pz = vz - pan * Math.sin(angle);
          position.set(vx, vy, vz);
          if (world.walk(px, pz)) position.set(px, vy, pz);
          camera.lookAt(target);
          lastChapter = chapter;
        }
        let nearest = -1,
          distance = Infinity;
        let inspect = false;
        if (free && !disabled) {
          let pad: Gamepad | null = null;
          if (pollGamepads) {
            try {
              pad = navigator.getGamepads()[0];
            } catch {
              // An embedding site's Permissions Policy may deny gamepad access.
              pollGamepads = false;
            }
          }
          const axes = pad?.axes;
          rotation.y += look.x - deadzone(axes?.[2]) * dt * 2;
          rotation.x = THREE.MathUtils.clamp(
            rotation.x + look.y - deadzone(axes?.[3]) * dt * 1.6,
            -1.36,
            1.36,
          );
          look.set(0, 0);
          direction.set(
            axis.x + key("KeyD") - key("KeyA") + deadzone(axes?.[0]),
            axis.y + key("KeyS") - key("KeyW") + deadzone(axes?.[1]),
          );
          direction.clampLength(0, 1).multiplyScalar(dt * 2.7);
          const c = Math.cos(rotation.y),
            s = Math.sin(rotation.y);
          const nx = position.x + direction.x * c + direction.y * s;
          const nz = position.z - direction.x * s + direction.y * c;
          if (world.walk(nx, position.z)) position.x = nx;
          if (world.walk(position.x, nz)) position.z = nz;
          position.y = THREE.MathUtils.damp(position.y, 1.6, 3, dt);
          const pressed = !!pad?.buttons[0]?.pressed;
          inspect = pressed && !buttonDown;
          buttonDown = pressed;
        }
        elapsed += dt;
        world.update(chapter, progress, elapsed);
        gl.render(scene, camera);
        resized = false;
        onView(position.x, position.z, rotation.y);
        if (!ready) {
          ready = true;
          setMessage("");
          onReady();
        }
        if (free) {
          const width = screen.clientWidth,
            height = screen.clientHeight;
          world.points.forEach((point, i) => {
            projected.copy(point).project(camera);
            const d = position.distanceTo(point);
            const pin = pins[i];
            pin.hidden =
              disabled ||
              d > 10 ||
              Math.abs(projected.x) > 1 - 44 / width ||
              Math.abs(projected.y) > 1 - 88 / height ||
              Math.abs(projected.z) > 1;
            if (pin.hidden) return;
            pin.style.transform =
              "translate3d(" +
              Math.round(((projected.x + 1) * width) / 2 - 22) +
              "px," +
              Math.round(((1 - projected.y) * height) / 2 - 22) +
              "px,0)";
            if (d < distance) {
              nearest = i;
              distance = d;
            }
          });
          if (inspect && nearest !== -1) onPoint(nearest);
        }
        frame = requestAnimationFrame(draw);
      }
      screen.addEventListener(
        "webglcontextrestored",
        () => {
          ready = false;
        },
        { signal },
      );
      draw(previous);
    }
    start().catch((error) => {
      if (signal.aborted) return;
      console.error(error);
      setMessage(
        renderer
          ? "Не удалось открыть пространство"
          : "Требуется поддержка WebGL 2",
      );
    });
    return () => {
      events.abort();
      clearInput();
      cancelAnimationFrame(frame);
      clearTimeout(restoreTimeout);
      observer?.disconnect();
      disposeScene(scene);
      renderer?.dispose();
    };
  }, [high, retry]);

  return (
    <div className="chronos-stage">
      <canvas
        key={String(high) + retry}
        ref={canvas}
        aria-label="Парк Ангелов. Перетяните для обзора. Перемещение клавишами WASD или джойстиком."
      />
      <div hidden={!free || !!message} ref={markers}>
        {chapters.map(({ title }, i) => (
          <button
            key={i}
            className="stage-point"
            aria-label={"Открыть материал " + title}
            onClick={() => props.onPoint(i)}
          >
            i
          </button>
        ))}
      </div>
      <div
        ref={joystick}
        className="stage-stick"
        hidden={!free || !!message}
        aria-hidden="true"
      />
      {message && (
        <div role="status" className="stage-status">
          {message}
          {message !== loading && message !== restoring && (
            <button onClick={() => setRetry((r) => r + 1)}>Повторить</button>
          )}
        </div>
      )}
    </div>
  );
}
