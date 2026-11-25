import http from 'k6/http';
import { check } from 'k6';
import exec from 'k6/execution';

const baseUrl = __ENV.BASE_URL || 'http://localhost:8080';
const rate = Number.parseInt(__ENV.RATE || '50', 10);
const duration = __ENV.DURATION || '5m';
const preAllocatedVUs = Number.parseInt(__ENV.PRE_ALLOCATED_VUS || '100', 10);
const maxVUs = Number.parseInt(__ENV.MAX_VUS || '300', 10);

export const options = {
  discardResponseBodies: true,
  summaryTrendStats: ['avg', 'med', 'p(90)', 'p(95)', 'p(99)', 'max'],
  scenarios: {
    popular_prompts: {
      executor: 'constant-arrival-rate',
      rate,
      timeUnit: '1s',
      duration,
      preAllocatedVUs,
      maxVUs,
      gracefulStop: '10s',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    checks: ['rate>0.99'],
  },
};

export default function () {
  // 홈 첫 페이지 70%, 1~3페이지 각 10%로 모든 비교 단계에서 같은 요청 분포를 사용한다.
  const bucket = exec.scenario.iterationInTest % 10;
  const page = bucket < 7 ? 0 : bucket - 6;
  const response = http.get(
    `${baseUrl}/api/v1/home/prompts/popular?page=${page}&size=12`,
    { tags: { endpoint: 'popular-prompts' } },
  );

  check(response, {
    'popular response is 200': (result) => result.status === 200,
  });
}
