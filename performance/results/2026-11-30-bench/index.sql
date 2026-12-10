drop index if exists idx_post_statistics_popular;
create index idx_post_statistics_popular on post_statistics (like_count desc, created_at desc, post_id desc);
create index if not exists idx_posts_latest on posts (created_at desc, post_id desc);
analyze post_statistics; analyze posts;
