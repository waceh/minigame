import { findMinimumPlans, parseStores } from './optimizer.js';
import { exampleBooks } from './example.js';

const STORAGE_KEY = 'book-branch-planner:v1';
const bookList = document.querySelector('#book-list');
const resultContent = document.querySelector('#result-content');
const subtitle = document.querySelector('#results-subtitle');
const message = document.querySelector('#editor-message');

function readSavedBooks() {
  try {
    const value = JSON.parse(localStorage.getItem(STORAGE_KEY));
    if (Array.isArray(value) && value.length && value.every(book => typeof book.title === 'string' && typeof book.stores === 'string')) return value;
  } catch { /* Storage may be blocked in private browsing. */ }
  return [{ title: '', stores: '' }, { title: '', stores: '' }];
}

let books = readSavedBooks();

function saveBooks() {
  try { localStorage.setItem(STORAGE_KEY, JSON.stringify(books)); } catch { /* Input still works without storage. */ }
}

function element(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function renderBooks(focusLast = false) {
  bookList.replaceChildren();
  books.forEach((book, index) => {
    const card = element('article', 'book-card');
    const heading = element('div', 'book-card-heading');
    heading.append(element('span', 'book-number', String(index + 1).padStart(2, '0')));
    heading.append(element('strong', '', `책 ${index + 1}`));
    const remove = element('button', 'remove-button', '삭제');
    remove.type = 'button';
    remove.dataset.remove = String(index);
    remove.setAttribute('aria-label', `책 ${index + 1} 삭제`);
    heading.append(remove);
    card.append(heading);

    const titleLabel = element('label', 'field-label', '책 제목');
    const title = element('input', 'title-input');
    title.type = 'text';
    title.placeholder = '예: 시간의 계곡';
    title.value = book.title;
    title.dataset.index = String(index);
    title.dataset.field = 'title';
    title.id = `book-title-${index}`;
    titleLabel.htmlFor = title.id;
    card.append(titleLabel, title);

    const storesLabel = element('label', 'field-label', '보유 지점');
    const stores = element('textarea', 'stores-input');
    stores.placeholder = '예: 일산점, 목동점, 노원역점';
    stores.rows = 2;
    stores.value = book.stores;
    stores.dataset.index = String(index);
    stores.dataset.field = 'stores';
    stores.id = `book-stores-${index}`;
    storesLabel.htmlFor = stores.id;
    card.append(storesLabel, stores);
    bookList.append(card);
  });
  if (focusLast) bookList.lastElementChild?.querySelector('input')?.focus();
}

function resetResults() {
  subtitle.textContent = '입력 내용을 확인하고 다시 계산해 주세요.';
  resultContent.replaceChildren();
  const empty = element('div', 'empty-state');
  empty.append(element('span', 'empty-icon', '⌁'), element('strong', '', '계산할 준비가 됐어요'), element('p', '', '‘최소 지점 찾기’를 눌러보세요.'));
  resultContent.append(empty);
}

function showError(text) {
  message.textContent = text;
  message.classList.add('error');
}

function renderResults(result, bookCount) {
  resultContent.replaceChildren();
  subtitle.textContent = `${bookCount}권을 살 수 있는 최소 지점 조합이에요.`;

  const summary = element('div', 'result-summary');
  const summaryLabel = element('span', 'summary-label', '필요한 최소 지점');
  const summaryValue = element('div', 'summary-value');
  summaryValue.append(element('strong', '', String(result.minimumStores)), element('span', '', '곳'));
  summary.append(summaryLabel, summaryValue, element('p', '', `가능한 조합 ${result.plans.length}개${result.truncated ? ' 이상' : ''}`));
  resultContent.append(summary);

  const list = element('div', 'plan-list');
  result.plans.forEach((plan, index) => {
    const card = element('article', `plan-card${index === 0 ? ' recommended' : ''}`);
    const top = element('div', 'plan-top');
    top.append(element('span', 'plan-rank', index === 0 ? '추천 조합' : `다른 조합 ${index + 1}`));
    top.append(element('span', 'plan-store-count', `${plan.stores.length}개 지점`));
    card.append(top);
    const names = element('h3', 'plan-name');
    plan.stores.forEach((store, storeIndex) => {
      if (storeIndex) names.append(element('span', 'plus', ' + '));
      names.append(document.createTextNode(store));
    });
    card.append(names);
    const allocation = element('div', 'allocation');
    plan.stores.forEach(store => {
      const row = element('div', 'allocation-row');
      row.append(element('span', 'store-dot'));
      row.append(element('strong', 'allocation-store', store));
      const titles = plan.assignments.filter(item => item.store === store).map(item => item.title);
      row.append(element('span', 'allocation-books', titles.join(' · ')));
      allocation.append(row);
    });
    card.append(allocation);
    list.append(card);
  });
  resultContent.append(list);
  if (result.truncated) resultContent.append(element('p', 'limit-note', '조합이 많아 처음 30개만 표시했습니다. 최소 지점 수는 정확하게 계산했습니다.'));
}

bookList.addEventListener('input', event => {
  const field = event.target.dataset.field;
  const index = Number(event.target.dataset.index);
  if (!field || !books[index]) return;
  books[index][field] = event.target.value;
  saveBooks();
  message.textContent = '';
  message.classList.remove('error');
  resetResults();
});

bookList.addEventListener('click', event => {
  const button = event.target.closest('[data-remove]');
  if (!button) return;
  books.splice(Number(button.dataset.remove), 1);
  if (!books.length) books.push({ title: '', stores: '' });
  saveBooks();
  renderBooks();
  resetResults();
});

document.querySelector('#add-book').addEventListener('click', () => {
  books.push({ title: '', stores: '' });
  saveBooks();
  renderBooks(true);
  resetResults();
});

document.querySelector('#load-example').addEventListener('click', () => {
  books = exampleBooks.map(book => ({ ...book }));
  saveBooks();
  renderBooks();
  message.textContent = '앞서 입력한 여섯 권을 불러왔어요.';
  message.classList.remove('error');
  resetResults();
  document.querySelector('#editor-title').scrollIntoView({ behavior: 'smooth', block: 'start' });
});

document.querySelector('#calculate').addEventListener('click', () => {
  const entered = books.map(book => ({ title: book.title.trim(), stores: parseStores(book.stores) }))
    .filter(book => book.title || book.stores.length);
  if (!entered.length) return showError('책 제목과 보유 지점을 입력해 주세요.');
  if (entered.some(book => !book.title)) return showError('모든 책의 제목을 입력해 주세요.');
  const result = findMinimumPlans(entered);
  if (result.missingBooks.length) return showError(`보유 지점이 없는 책: ${result.missingBooks.join(', ')}`);
  message.textContent = '';
  message.classList.remove('error');
  renderResults(result, entered.length);
  if (window.innerWidth < 900) document.querySelector('#results-title').scrollIntoView({ behavior: 'smooth', block: 'start' });
});

renderBooks();
