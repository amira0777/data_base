"use strict";

const byId = id => document.getElementById(id);
const element = (tag, text, cls = "") => {
  const node = document.createElement(tag);
  node.className = cls;
  if (text !== null) node.textContent = text;
  return node;
};

const percent = (part, all) => all
  ? (part / all).toLocaleString("ru-RU", { style: "percent", maximumFractionDigits: 2 })
  : "—";

function money(value) {
  // Числа из NUMERIC отображаем без перевода дробной части в двоичную.
  const [whole, cents = "00"] = String(value).split(".");
  const fraction = cents === "00" ? "" : "," + cents;
  return BigInt(whole).toLocaleString("ru-RU") + fraction + " ₽";
}

const messages = (id, message) => {
  byId(id).textContent = message;
  byId(id).hidden = !message;
};

async function read(path, signal) {
  const response = await fetch(path, { signal });
  const result = await response.json();
  if (!response.ok) throw new Error(result.error);
  return result;
}

let allRooms = [];
const ready = byId("ready");
const building = byId("building");
const day = byId("day");

let start = 0;
const perPage = 6;

function showRooms(offset = 0) {
  const filtered = allRooms.filter(r =>
    r.bookable && (!building.value || String(r.building_id) === building.value)
      && (!ready.checked || r.condition === "ready")
  );
  start = Math.max(0, Math.min(offset, filtered.length - 1));
  const end = Math.min(start + perPage, filtered.length);
  byId("pager").hidden = filtered.length <= perPage;
  byId("back").disabled = !start;
  byId("forward").disabled = end === filtered.length;
  byId("range").textContent = (start + 1) + "–" + end + " из " + filtered.length;
  byId("results").replaceChildren(...filtered.slice(start, end).map(r => {
    const row = element("tr", null);
    const location = element("td", "№ " + r.room_no);
    location.append(element("small", r.building_name + " · эт. " + r.floor_no));
    const state = element("td", null);
    state.append(element("span", r.condition === "ready" ? "Готов" : "На уборке", r.condition));
    row.append(location, element("td", r.category), element("td", r.capacity), state,
      element("td", money(r.base_rate)));
    return row;
  }));
  byId("available").textContent = filtered.length;
  byId("empty").hidden = filtered.length > 0;
}

function overview(rows) {
  // LEFT JOIN сохраняет корпуса без номеров. Такие строки не входят в фонд.
  const groups = new Map(rows.map(r => [r.building_id, r.building_name]));
  allRooms = rows.filter(r => r.room_id !== null);
  const old = building.value;
  building.replaceChildren(new Option("Все корпуса", ""));
  byId("buildings").replaceChildren();
  const total = allRooms.filter(r => r.reserved).length;
  byId("percent").textContent = percent(total, allRooms.length);
  byId("count").textContent = "Забронировано " + total + " из " + allRooms.length;
  for (const [id, name] of groups) {
    building.append(new Option(name, String(id)));
    const group = allRooms.filter(r => r.building_id === id);
    const used = group.filter(r => r.reserved).length;
    const free = group.filter(r => r.bookable).length;
    const repair = group.length - used - free;
    const item = element("div", null, "building");
    const rail = element("div", null, "rail");
    rail.title = "Забронировано " + used + " · Доступно " + free + " · Ремонт " + repair;
    rail.setAttribute("role", "img");
    rail.setAttribute("aria-label", rail.title);
    for (const [cls, count] of [["occupied", used], ["open", free]]) {
      const part = element("span", null, cls);
      part.style.width = (group.length ? 100 * count / group.length : 0) + "%";
      rail.append(part);
    }
    if (!group.length) rail.style.visibility = "hidden";
    item.append(element("b", name), rail,
      element("span", used + " из " + group.length, "ratio"), element("strong", percent(used, group.length)));
    byId("buildings").append(item);
  }
  if (groups.has(Number(old))) building.value = old;
  showRooms();
}

function showBill({bill, orders}) {
  byId("order-title").textContent = "Выполненные услуги по брони № " + bill.booking_id;
  byId("orders").replaceChildren(...orders.map(order => {
    const item = element("div", null, "item");
    const detail = element("div", null);
    detail.append(element("b", order.name), element("small",
      "Поз. " + order.line_no + " · " + order.quantity + " × " + money(order.unit_price)));
    item.append(detail, element("span", money(order.amount)));
    return item;
  }));
  if (!orders.length) byId("orders").append(element("p", "Начислений за услуги нет.", "note"));
  byId("sums").replaceChildren();
  for (const [title, value] of [
    ["Проживание", bill.room_total], ["Услуги", bill.service_total],
    ["Всего начислено", bill.total], ["Оплачено", bill.paid]
  ]) {
    byId("sums").append(element("dt", title), element("dd", money(value)));
  }
  const credit = String(bill.balance).startsWith("-");
  byId("balance").replaceChildren(element("span", credit ? "Переплата" : "К оплате"),
    element("strong", money(String(bill.balance).replace(/^-/, ""))));
}

const requests = {};
async function refresh(path, areas, label, render) {
  requests[label]?.abort();
  const request = new AbortController();
  requests[label] = request;
  areas.forEach(id => byId(id).hidden = true);
  messages(label, "Загрузка…");
  try {
    const data = await read(path, request.signal);
    if (request.signal.aborted) return;
    render(data);
    areas.forEach(id => byId(id).hidden = false);
    messages(label, "");
  } catch (e) {
    if (!request.signal.aborted) {
      messages(label, e instanceof TypeError ? "Сервер недоступен. Повторите запрос." : e.message);
    }
  }
}

function updateRooms() {
  if (day.reportValidity()) {
    byId("date-label").textContent = day.valueAsDate.toLocaleDateString("ru-RU", {
      year: "numeric", month: "long", day: "numeric", timeZone: "UTC"
    });
    refresh("/api/rooms?date=" + day.value, ["overview", "list"], "issue", data => overview(data.rooms));
  }
}

function updateBill() {
  refresh("/api/bill?id=" + encodeURIComponent(byId("booking").value), ["bill"], "bill-msg", showBill);
}

byId("lookup").addEventListener("submit", event => {
  event.preventDefault();
  updateBill();
});
building.addEventListener("change", () => showRooms());
ready.addEventListener("change", () => showRooms());
byId("back").addEventListener("click", () => showRooms(start - perPage));
byId("forward").addEventListener("click", () => showRooms(start + perPage));
day.addEventListener("change", updateRooms);
day.addEventListener("click", event => {
  if (day.showPicker && event.isTrusted && navigator.userActivation?.isActive) {
    event.preventDefault();
    day.showPicker();
  }
});
for (const name of ["prev", "next"]) {
  byId(name).addEventListener("click", () => {
    if (!day.reportValidity()) return;
    if (name === "prev") day.stepDown();
    else day.stepUp();
    updateRooms();
  });
}

updateRooms();
updateBill();
