export function parseStores(value) {
  return [...new Set(String(value || '')
    .split(/[,，\n]+/)
    .map(store => store.trim().replace(/\s+/g, ' '))
    .filter(Boolean))];
}

export function findMinimumPlans(books, maxPlans = 30) {
  const missingBooks = books.filter(book => !book.stores?.length).map(book => book.title);
  if (!books.length || missingBooks.length) {
    return { minimumStores: 0, plans: [], missingBooks, truncated: false };
  }

  const storeCoverage = new Map();
  books.forEach((book, bookIndex) => {
    for (const store of new Set(book.stores)) {
      if (!storeCoverage.has(store)) storeCoverage.set(store, new Set());
      storeCoverage.get(store).add(bookIndex);
    }
  });
  const storeOrder = [...storeCoverage.keys()];
  const storeIndex = new Map(storeOrder.map((store, index) => [store, index]));
  const allBooks = new Set(books.map((_, index) => index));
  const solutions = new Map();
  let minimumStores = 0;
  let truncated = false;

  function search(selected, uncovered, target) {
    if (truncated) return;
    if (!uncovered.size) {
      if (selected.length === target) {
        const stores = [...selected].sort((a, b) => storeIndex.get(a) - storeIndex.get(b));
        const key = stores.join('\u0000');
        if (!solutions.has(key)) {
          if (solutions.size >= maxPlans) truncated = true;
          else solutions.set(key, stores);
        }
      }
      return;
    }
    if (selected.length >= target) return;

    const candidatesByBook = [...uncovered].map(bookIndex =>
      books[bookIndex].stores.filter(store => !selected.includes(store)));
    const candidates = candidatesByBook.reduce((smallest, current) =>
      current.length < smallest.length ? current : smallest);
    for (const store of candidates) {
      const nextUncovered = new Set([...uncovered].filter(index => !storeCoverage.get(store).has(index)));
      search([...selected, store], nextUncovered, target);
    }
  }

  for (let target = 1; target <= storeOrder.length; target++) {
    search([], allBooks, target);
    if (solutions.size) {
      minimumStores = target;
      break;
    }
  }

  const plans = [...solutions.values()].map(stores => {
    const byCoverage = [...stores].sort((a, b) =>
      storeCoverage.get(b).size - storeCoverage.get(a).size || storeIndex.get(a) - storeIndex.get(b));
    const assignments = books.map(book => ({
      title: book.title,
      store: byCoverage.find(store => book.stores.includes(store)),
    }));
    const counts = stores.map(store => assignments.filter(item => item.store === store).length);
    return { stores, assignments, maxBooksAtOneStore: Math.max(...counts) };
  }).sort((a, b) => b.maxBooksAtOneStore - a.maxBooksAtOneStore ||
    a.stores.join('').localeCompare(b.stores.join(''), 'ko'));

  return { minimumStores, plans, missingBooks: [], truncated };
}
