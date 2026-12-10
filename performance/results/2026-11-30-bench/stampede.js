import http from 'k6/http';
import { check } from 'k6';
// 모든 요청이 같은 캐시 키(인기순 0페이지)를 노린다 → 키 하나가 만료되는 순간의 동시 미스를 본다.
export const options = {
  discardResponseBodies: true,
  summaryTrendStats: ['avg', 'med', 'p(95)', 'p(99)', 'max'],
  scenarios: { hot_key: { executor: 'constant-arrival-rate', rate: Number(__ENV.RATE || 100), timeUnit: '1s',
    duration: __ENV.DURATION || '60s', preAllocatedVUs: 200, maxVUs: 400, gracefulStop: '10s' } },
};
export default function () {
  const r = http.get(`${__ENV.BASE_URL || 'http://localhost:8080'}/api/v1/home/prompts/popular?page=0&size=12`);
  check(r, { '200': (x) => x.status === 200 });
}
