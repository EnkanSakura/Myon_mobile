export function formatShortDate(iso: string | null | undefined): string {
  if (!iso || iso.trim().length === 0) {
    return '—';
  }
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) {
    return iso.slice(0, 10);
  }
  // Asia/Shanghai UTC+8
  const shifted = new Date(date.getTime() + 8 * 3600 * 1000);
  const y = shifted.getUTCFullYear();
  const m = String(shifted.getUTCMonth() + 1).padStart(2, '0');
  const d = String(shifted.getUTCDate()).padStart(2, '0');
  const hh = String(shifted.getUTCHours()).padStart(2, '0');
  const mm = String(shifted.getUTCMinutes()).padStart(2, '0');
  return `${y}.${m}.${d} ${hh}:${mm}`;
}

export function formatMonthDay(dayStr: string): string {
  if (dayStr.length >= 10) {
    return `${dayStr.slice(5, 7)}.${dayStr.slice(8, 10)}`;
  }
  return dayStr;
}

export function formatNumber(n: number): string {
  const s = Math.round(n).toString();
  const parts: string[] = [];
  let i = s.length;
  while (i > 3) {
    parts.unshift(s.slice(i - 3, i));
    i -= 3;
  }
  parts.unshift(s.slice(0, i));
  return parts.join(',');
}

export function formatNowTime(): string {
  const shifted = new Date(Date.now() + 8 * 3600 * 1000);
  const hh = String(shifted.getUTCHours()).padStart(2, '0');
  const mm = String(shifted.getUTCMinutes()).padStart(2, '0');
  const ss = String(shifted.getUTCSeconds()).padStart(2, '0');
  return `${hh}:${mm}:${ss}`;
}

export function splitAliases(raw: string): string[] {
  const seen = new Set<string>();
  const out: string[] = [];
  const items = raw.split(/[,，\n]/);
  for (let i = 0; i < items.length; i++) {
    const t = items[i].trim();
    if (t.length > 0 && !seen.has(t)) {
      seen.add(t);
      out.push(t);
    }
  }
  return out;
}

export function computeDeltaPercent(current: number, prev: number): string {
  if (prev <= 0) {
    return current > 0 ? '新增' : '持平';
  }
  const pct = ((current - prev) / prev) * 100;
  const sign = pct > 0 ? '+' : '';
  return `较昨日 ${sign}${pct.toFixed(1)}%`;
}
