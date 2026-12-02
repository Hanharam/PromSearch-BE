-- 인기순 ORDER BY(like_count, created_at, post_id)를 통계 테이블 인덱스 하나로 처리해
-- 같은 좋아요 수 구간의 추가 정렬(Incremental Sort)을 없앤다.
drop index if exists idx_post_statistics_popular;
create index idx_post_statistics_popular
    on post_statistics (like_count desc, created_at desc, post_id desc);

-- 최신순 홈 목록(order by created_at desc, post_id desc)을 인덱스 순서로 읽고 LIMIT에서 멈춘다.
create index if not exists idx_posts_latest
    on posts (created_at desc, post_id desc);
