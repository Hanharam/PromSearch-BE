explain (analyze, buffers, verbose)
select p.post_id,
       p.title,
       p.thumbnail_image_url,
       p.output_type,
       p.content_type,
       p.price_point,
       p.created_at,
       u.user_id,
       u.nickname,
       u.profile_image_url,
       u.profile_image_object_key,
       coalesce(s.view_count, 0),
       coalesce(s.like_count, 0),
       coalesce(s.comment_count, 0),
       coalesce(s.copy_count, 0)
from posts p
join post_statistics s on s.post_id = p.post_id
join users u on u.user_id = p.user_id
where p.status = 'ACTIVE'
  and p.visibility = 'PUBLIC'
  and p.deleted_at is null
  and p.content_type in ('FREE', 'PREMIUM')
  and u.status = 'ACTIVE'
  and u.deleted_at is null
order by s.like_count desc, p.created_at desc, p.post_id desc
limit 12 offset 0;

explain (analyze, buffers, verbose)
select count(p.post_id)
from posts p
join users u on u.user_id = p.user_id
where p.status = 'ACTIVE'
  and p.visibility = 'PUBLIC'
  and p.deleted_at is null
  and p.content_type in ('FREE', 'PREMIUM')
  and u.status = 'ACTIVE'
  and u.deleted_at is null;
