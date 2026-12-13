"use strict";

// Two small SVG charts: ranked bars and one line over time. Each shows one series, so the heading
// names it and no legend is needed. Every chart sits beside a table with the same numbers.

const Charts = (() => {
  const SVG = "http://www.w3.org/2000/svg";

  function node(tag, attributes = {}, text) {
    const element = document.createElementNS(SVG, tag);
    for (const [name, value] of Object.entries(attributes)) element.setAttribute(name, value);
    if (text !== undefined) element.textContent = text;
    return element;
  }

  // Round steps such as 1, 2, 5, 10, 20, 50, for at most about five grid lines.
  function niceStep(maximum, lines = 4) {
    const raw = Math.max(maximum, 1e-9) / lines;
    const base = Math.pow(10, Math.floor(Math.log10(raw)));
    for (const factor of [1, 2, 5, 10]) {
      if (raw <= factor * base) return factor * base;
    }
    return 10 * base;
  }

  function tooltip(container) {
    const box = document.createElement("div");
    box.className = "tooltip";
    box.hidden = true;
    container.append(box);
    return {
      show(x, y, value, label) {
        const strong = document.createElement("strong");
        strong.textContent = value;
        box.replaceChildren(strong, document.createTextNode(label));
        box.hidden = false;
        const left = Math.min(Math.max(0, x + 12), container.clientWidth - box.offsetWidth);
        box.style.left = `${left}px`;
        box.style.top = `${Math.max(0, y - box.offsetHeight - 8)}px`;
      },
      hide() {
        box.hidden = true;
      },
    };
  }

  // A bar with its end rounded and its start square, on the baseline.
  function barPath(x, y, width, height) {
    const radius = Math.min(4, width, height / 2);
    return `M${x},${y}h${width - radius}a${radius},${radius} 0 0 1 ${radius},${radius}` +
      `v${height - 2 * radius}a${radius},${radius} 0 0 1 ${-radius},${radius}h${radius - width}z`;
  }

  /** rows: [{label, value}], drawn in the order given. */
  function bars(container, rows, format) {
    container.classList.add("chart");
    const draw = () => {
      const width = Math.max(320, container.clientWidth);
      const labelWidth = Math.min(180, width * 0.3);
      const room = width - labelWidth - 90;
      const rowHeight = 28;
      const maximum = Math.max(...rows.map((row) => row.value), 1e-9);
      const svg = node("svg", { viewBox: `0 0 ${width} ${rows.length * rowHeight + 4}`, role: "img" });
      const tip = tooltip(container);

      rows.forEach((row, index) => {
        const y = index * rowHeight + 4;
        const length = Math.max(1, (row.value / maximum) * room);
        svg.append(node("text", { x: labelWidth - 8, y: y + 14, "text-anchor": "end" }, row.label));
        svg.append(node("path", { class: "bar", d: barPath(labelWidth, y + 2, length, 16) }));
        svg.append(node("text", { class: "value", x: labelWidth + length + 6, y: y + 14 }, format(row.value)));
        const hit = node("rect", { class: "hit", x: 0, y, width, height: rowHeight, tabindex: 0 });
        const show = () => tip.show(labelWidth + length, y + 4, format(row.value), row.label);
        hit.addEventListener("pointerenter", show);
        hit.addEventListener("focus", show);
        hit.addEventListener("pointerleave", tip.hide);
        hit.addEventListener("blur", tip.hide);
        svg.append(hit);
      });
      svg.append(node("line", { class: "axis", x1: labelWidth, x2: labelWidth, y1: 2, y2: rows.length * rowHeight + 2 }));
      container.prepend(svg);
    };
    whenSized(container, draw);
  }

  /**
   * points: [{x, y, label}] in order of x. options: {format, formatX, limit: {value, label}}.
   */
  function line(container, points, options) {
    container.classList.add("chart");
    const draw = () => {
      const width = Math.max(320, container.clientWidth);
      const height = 220;
      const left = 52, right = 12, top = 8, bottom = 24;
      const firstX = points[0].x;
      const lastX = Math.max(points[points.length - 1].x, firstX + 1);
      const peak = Math.max(...points.map((p) => p.y), options.limit ? options.limit.value : 0, 1e-9);
      const step = niceStep(peak);
      const top_value = Math.ceil(peak / step) * step;
      const toX = (x) => left + ((x - firstX) / (lastX - firstX)) * (width - left - right);
      const toY = (y) => top + (1 - y / top_value) * (height - top - bottom);

      const svg = node("svg", { viewBox: `0 0 ${width} ${height}`, role: "img" });
      for (let value = 0; value <= top_value + step / 2; value += step) {
        svg.append(node("line", { class: value === 0 ? "axis" : "grid", x1: left, x2: width - right, y1: toY(value), y2: toY(value) }));
        svg.append(node("text", { x: left - 6, y: toY(value) + 4, "text-anchor": "end" }, String(Math.round(value * 100) / 100)));
      }
      const ticks = 6;
      for (let i = 0; i <= ticks; i++) {
        const x = firstX + ((lastX - firstX) * i) / ticks;
        svg.append(node("text", { x: toX(x), y: height - 6, "text-anchor": i === 0 ? "start" : i === ticks ? "end" : "middle" }, options.formatX(x)));
      }

      const path = points.map((p, i) => `${i ? "L" : "M"}${toX(p.x).toFixed(1)},${toY(p.y).toFixed(1)}`).join("");
      svg.append(node("path", { class: "area", d: `${path}L${toX(points[points.length - 1].x)},${toY(0)}L${toX(firstX)},${toY(0)}z` }));
      svg.append(node("path", { class: "line", d: path }));
      if (options.limit) {
        const y = toY(options.limit.value);
        svg.append(node("line", { class: "limit", x1: left, x2: width - right, y1: y, y2: y }));
        svg.append(node("text", { x: width - right, y: y - 4, "text-anchor": "end" }, options.limit.label));
      }

      const cross = node("line", { class: "axis", y1: top, y2: height - bottom, visibility: "hidden" });
      const dot = node("circle", { class: "dot", r: 4, visibility: "hidden" });
      svg.append(cross, dot);
      const tip = tooltip(container);
      const hit = node("rect", { class: "hit", x: left, y: top, width: width - left - right, height: height - top - bottom });
      hit.addEventListener("pointermove", (event) => {
        const box = svg.getBoundingClientRect();
        const scale = width / box.width;
        const wanted = firstX + ((event.clientX - box.left) * scale - left) / (width - left - right) * (lastX - firstX);
        let nearest = points[0];
        for (const p of points) if (Math.abs(p.x - wanted) < Math.abs(nearest.x - wanted)) nearest = p;
        for (const [element, attributes] of [[cross, { x1: toX(nearest.x), x2: toX(nearest.x) }], [dot, { cx: toX(nearest.x), cy: toY(nearest.y) }]]) {
          for (const [name, value] of Object.entries(attributes)) element.setAttribute(name, value);
          element.setAttribute("visibility", "visible");
        }
        tip.show(toX(nearest.x) / scale, toY(nearest.y) / scale, options.format(nearest.y), `${options.formatX(nearest.x)}  ${nearest.label}`);
      });
      hit.addEventListener("pointerleave", () => {
        cross.setAttribute("visibility", "hidden");
        dot.setAttribute("visibility", "hidden");
        tip.hide();
      });
      svg.append(hit);
      container.prepend(svg);
    };
    whenSized(container, draw);
  }

  // A hidden tab has no width, so a chart is drawn once its container does.
  function whenSized(container, draw) {
    let drawnWidth = 0;
    new ResizeObserver(() => {
      if (container.clientWidth > 0 && Math.abs(container.clientWidth - drawnWidth) > 8) {
        drawnWidth = container.clientWidth;
        container.replaceChildren();
        draw();
      }
    }).observe(container);
  }

  return { bars, line, niceStep };
})();

if (typeof module !== "undefined") module.exports = Charts;
