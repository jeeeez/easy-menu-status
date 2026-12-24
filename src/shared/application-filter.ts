export function normalizeApplicationText(value: string) {
  return value
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

export function isApplicationBlocked(
  application: { name: string; path: string },
  blacklist: string[],
) {
  if (blacklist.length === 0) return false;
  const normalizedName = normalizeApplicationText(application.name);
  const lowerPath = application.path.toLowerCase();
  return blacklist.some((entry) => {
    const trimmed = entry.trim();
    if (!trimmed) return false;
    const normalizedEntry = normalizeApplicationText(trimmed);
    const lowerEntry = trimmed.toLowerCase();
    return (
      (normalizedEntry && normalizedName === normalizedEntry) ||
      lowerPath === lowerEntry ||
      lowerPath.endsWith(`/${lowerEntry}`)
    );
  });
}
