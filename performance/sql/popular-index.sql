create index if not exists idx_post_statistics_popular
    on post_statistics (like_count desc, post_id desc);
analyze post_statistics;
