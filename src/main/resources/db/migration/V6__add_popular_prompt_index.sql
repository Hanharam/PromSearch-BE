-- 인기 목록은 통계 테이블을 like_count 내림차순으로 읽고 post_id로 게시물을 조인한다.
-- created_at은 posts에 있어 PostgreSQL이 like_count를 선행 정렬로 사용한 뒤 같은 값 구간만 추가 정렬한다.
create index if not exists idx_post_statistics_popular
    on post_statistics (like_count desc, post_id desc);
