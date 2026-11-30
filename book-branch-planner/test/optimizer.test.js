import test from 'node:test';
import assert from 'node:assert/strict';
import { findMinimumPlans, parseStores } from '../public/optimizer.js';

test('parses comma and line separated stores without duplicates', () => {
  assert.deepEqual(parseStores(' 일산점, 목동점\n일산점， 노원역점 '), ['일산점', '목동점', '노원역점']);
});

test('finds every minimum two-store combination in the six-book example', () => {
  const books = [
    { title: '시간의 계곡', stores: ['일산점', '목동점'] },
    { title: '수족관', stores: ['일산점', '노원역점'] },
    { title: '불안', stores: ['일산점', '노원역점'] },
    { title: '스스로 깨어라', stores: ['목동점', '서울대입구역점', '종로점'] },
    { title: '급류', stores: ['일산점', '목동점', '노원역점', '서울대입구역점'] },
    { title: '구의 증명', stores: ['일산점', '노원역점', '서울대입구역점'] },
  ];
  const result = findMinimumPlans(books);
  assert.equal(result.minimumStores, 2);
  assert.deepEqual(result.plans.map(plan => plan.stores.join(' + ')).sort(), [
    '목동점 + 노원역점',
    '일산점 + 목동점',
    '일산점 + 서울대입구역점',
    '일산점 + 종로점',
  ].sort());
  for (const plan of result.plans) {
    assert.equal(plan.assignments.length, books.length);
    for (const assignment of plan.assignments) assert.ok(plan.stores.includes(assignment.store));
  }
});

test('reports books with no stores instead of an impossible recommendation', () => {
  const result = findMinimumPlans([
    { title: '있는 책', stores: ['일산점'] },
    { title: '없는 책', stores: [] },
  ]);
  assert.deepEqual(result.missingBooks, ['없는 책']);
  assert.deepEqual(result.plans, []);
});

test('uses one store when it covers every book', () => {
  const result = findMinimumPlans([
    { title: 'A', stores: ['일산점', '목동점'] },
    { title: 'B', stores: ['일산점'] },
  ]);
  assert.equal(result.minimumStores, 1);
  assert.deepEqual(result.plans[0].stores, ['일산점']);
});
