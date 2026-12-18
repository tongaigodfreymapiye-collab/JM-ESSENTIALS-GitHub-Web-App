-- JM Essentials Rewards & Monthly Photo Competition
-- Run once in Supabase SQL Editor. Defaults: 5% friend discount, 5% referrer coupon,
-- reward on Delivered, 90-day expiry. This backend is a foundation to connect to the app.
create extension if not exists pgcrypto;

create or replace function public.jm_make_referral_code() returns text
language sql volatile as $$ select 'JM' || upper(substr(encode(gen_random_bytes(6),'hex'),1,8)); $$;

create table if not exists public.jm_profiles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 full_name text not null, phone text, referral_code text not null unique default public.jm_make_referral_code(),
 created_at timestamptz not null default now()
);
create table if not exists public.jm_orders (
 id uuid primary key default gen_random_uuid(), order_number text unique not null,
 customer_id uuid not null references auth.users(id), status text not null default 'New',
 subtotal numeric(12,2) not null check(subtotal>=0), referral_code text, referral_id uuid,
 friend_discount_percent numeric(5,2) not null default 0, discount_amount numeric(12,2) not null default 0,
 total numeric(12,2) not null check(total>=0), created_at timestamptz not null default now(), delivered_at timestamptz
);
create table if not exists public.jm_referrals (
 id uuid primary key default gen_random_uuid(), referrer_id uuid not null references public.jm_profiles(user_id),
 referred_customer_id uuid not null references public.jm_profiles(user_id), order_id uuid not null unique references public.jm_orders(id),
 referral_code text not null, status text not null default 'Pending delivery' check(status in ('Pending delivery','Delivered','Cancelled')),
 reward_coupon_id uuid, created_at timestamptz not null default now(), rewarded_at timestamptz,
 constraint jm_no_self_referral check(referrer_id<>referred_customer_id), constraint jm_one_referrer_per_new_customer unique(referred_customer_id)
);
create table if not exists public.jm_coupons (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references public.jm_profiles(user_id),
 code text not null unique, discount_percent numeric(5,2) not null default 5 check(discount_percent>0 and discount_percent<=100),
 coupon_type text not null check(coupon_type in ('referrer_reward','campaign_prize','admin_adjustment')),
 status text not null default 'available' check(status in ('available','redeemed','expired','revoked')),
 source_order_id uuid references public.jm_orders(id), redeemed_order_id uuid references public.jm_orders(id),
 created_at timestamptz not null default now(), expires_at timestamptz not null default(now()+interval '90 days'), redeemed_at timestamptz
);
alter table public.jm_referrals drop constraint if exists jm_referrals_reward_coupon_id_fkey;
alter table public.jm_referrals add constraint jm_referrals_reward_coupon_id_fkey foreign key(reward_coupon_id) references public.jm_coupons(id);
create table if not exists public.jm_photo_entries (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references auth.users(id) on delete cascade,
 photo_path text not null, caption text, competition_month date not null default date_trunc('month',now())::date,
 status text not null default 'Pending review' check(status in ('Pending review','Approved','Winner','Rejected')),
 submission_consent boolean not null default false, public_marketing_consent boolean not null default false,
 submitted_at timestamptz not null default now(), reviewed_at timestamptz, reviewed_by uuid references auth.users(id)
);

create or replace function public.jm_create_rewards_profile() returns trigger
language plpgsql security definer set search_path=public as $$
begin
 insert into public.jm_profiles(user_id,full_name,phone)
 values(new.id,coalesce(new.raw_user_meta_data->>'full_name','JM Customer'),new.raw_user_meta_data->>'phone')
 on conflict(user_id) do nothing; return new;
end; $$;
drop trigger if exists jm_auth_user_rewards_profile on auth.users;
create trigger jm_auth_user_rewards_profile after insert on auth.users for each row execute procedure public.jm_create_rewards_profile();

-- Apply a referrer's link to the referred customer's first order.
create or replace function public.jm_attach_referral(p_order_id uuid,p_referral_code text) returns numeric
language plpgsql security definer set search_path=public as $$
declare o public.jm_orders%rowtype; r public.jm_profiles%rowtype; rid uuid;
begin
 select * into o from public.jm_orders where id=p_order_id and customer_id=auth.uid() for update;
 if not found then raise exception 'Order not found for this customer'; end if;
 if o.status<>'New' then raise exception 'Referral code can only be applied before processing'; end if;
 if o.discount_amount > 0 then raise exception 'Referral and coupon discounts cannot be combined'; end if;
 select * into r from public.jm_profiles where referral_code=upper(trim(p_referral_code));
 if not found then raise exception 'Referral code is invalid'; end if;
 if r.user_id=auth.uid() then raise exception 'You cannot refer yourself'; end if;
 if exists(select 1 from public.jm_referrals where referred_customer_id=auth.uid()) then raise exception 'Referral offer already used'; end if;
 if exists(select 1 from public.jm_orders where customer_id=auth.uid() and id<>p_order_id) then raise exception '5% friend offer is for first-time customers only'; end if;
 insert into public.jm_referrals(referrer_id,referred_customer_id,order_id,referral_code)
 values(r.user_id,auth.uid(),p_order_id,r.referral_code) returning id into rid;
 update public.jm_orders set referral_code=r.referral_code,referral_id=rid,friend_discount_percent=5,
 discount_amount=discount_amount+round(subtotal*0.05,2),total=greatest(0,total-round(subtotal*0.05,2)) where id=p_order_id;
 return 5;
end; $$;

-- Automatic referrer reward when the referred order is marked Delivered.
create or replace function public.jm_issue_referrer_coupon_on_delivery() returns trigger
language plpgsql security definer set search_path=public as $$
declare ref public.jm_referrals%rowtype; cid uuid; ccode text;
begin
 if new.status='Cancelled' and old.status is distinct from 'Cancelled' and new.referral_id is not null then
  update public.jm_referrals set status='Cancelled' where id=new.referral_id and status='Pending delivery';
 elsif new.status='Delivered' and old.status is distinct from 'Delivered' and new.referral_id is not null then
  select * into ref from public.jm_referrals where id=new.referral_id and status='Pending delivery' for update;
  if found then
   ccode:='JM5-'||upper(substr(encode(gen_random_bytes(5),'hex'),1,7));
   insert into public.jm_coupons(owner_id,code,discount_percent,coupon_type,source_order_id,expires_at)
   values(ref.referrer_id,ccode,5,'referrer_reward',new.id,now()+interval '90 days') returning id into cid;
   update public.jm_referrals set status='Delivered',reward_coupon_id=cid,rewarded_at=now() where id=ref.id;
   new.delivered_at:=now();
  end if;
 end if; return new;
end; $$;
drop trigger if exists jm_order_delivered_reward on public.jm_orders;
create trigger jm_order_delivered_reward before update of status on public.jm_orders for each row execute procedure public.jm_issue_referrer_coupon_on_delivery();

create or replace function public.jm_redeem_coupon(p_order_id uuid,p_coupon_code text) returns numeric
language plpgsql security definer set search_path=public as $$
declare o public.jm_orders%rowtype; c public.jm_coupons%rowtype; d numeric(12,2);
begin
 select * into o from public.jm_orders where id=p_order_id and customer_id=auth.uid() for update;
 if not found then raise exception 'Order not found'; end if;
 select * into c from public.jm_coupons where code=upper(trim(p_coupon_code)) and owner_id=auth.uid() and status='available' and expires_at>now() for update;
 if not found then raise exception 'Coupon is invalid, expired or already used'; end if;
 if o.discount_amount > 0 then raise exception 'Discounts cannot be combined on the same order'; end if;
 d:=round(o.subtotal*c.discount_percent/100,2);
 update public.jm_coupons set status='redeemed',redeemed_order_id=p_order_id,redeemed_at=now() where id=c.id;
 update public.jm_orders set discount_amount=discount_amount+d,total=greatest(0,total-d) where id=p_order_id;
 return d;
end; $$;

create or replace function public.jm_is_admin() returns boolean language sql stable as $$
 select coalesce(auth.jwt()->'app_metadata'->>'role','')='admin'; $$;

alter table public.jm_profiles enable row level security;
alter table public.jm_orders enable row level security;
alter table public.jm_referrals enable row level security;
alter table public.jm_coupons enable row level security;
alter table public.jm_photo_entries enable row level security;

drop policy if exists "Customers read own profile" on public.jm_profiles;
create policy "Customers read own profile" on public.jm_profiles for select to authenticated using(user_id=auth.uid() or public.jm_is_admin());
drop policy if exists "Customers read own orders" on public.jm_orders;
create policy "Customers read own orders" on public.jm_orders for select to authenticated using(customer_id=auth.uid() or public.jm_is_admin());
drop policy if exists "Customers create own orders" on public.jm_orders;
create policy "Customers create own orders" on public.jm_orders for insert to authenticated with check(customer_id=auth.uid());
drop policy if exists "Admins update orders" on public.jm_orders;
create policy "Admins update orders" on public.jm_orders for update to authenticated using(public.jm_is_admin()) with check(public.jm_is_admin());
drop policy if exists "Referral parties read referral" on public.jm_referrals;
create policy "Referral parties read referral" on public.jm_referrals for select to authenticated using(referrer_id=auth.uid() or referred_customer_id=auth.uid() or public.jm_is_admin());
drop policy if exists "Coupon owner reads own coupons" on public.jm_coupons;
create policy "Coupon owner reads own coupons" on public.jm_coupons for select to authenticated using(owner_id=auth.uid() or public.jm_is_admin());
drop policy if exists "Customers read own photo entries" on public.jm_photo_entries;
create policy "Customers read own photo entries" on public.jm_photo_entries for select to authenticated using(customer_id=auth.uid() or public.jm_is_admin());
drop policy if exists "Customers submit own photo entries" on public.jm_photo_entries;
create policy "Customers submit own photo entries" on public.jm_photo_entries for insert to authenticated with check(customer_id=auth.uid() and submission_consent=true);
drop policy if exists "Admins review photo entries" on public.jm_photo_entries;
create policy "Admins review photo entries" on public.jm_photo_entries for update to authenticated using(public.jm_is_admin()) with check(public.jm_is_admin());

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('jm-contest-photos','jm-contest-photos',false,5242880,array['image/jpeg','image/png','image/webp']) on conflict(id) do nothing;
drop policy if exists "Customer uploads own contest photos" on storage.objects;
create policy "Customer uploads own contest photos" on storage.objects for insert to authenticated
with check(bucket_id='jm-contest-photos' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "Customer reads own contest photos" on storage.objects;
create policy "Customer reads own contest photos" on storage.objects for select to authenticated
using(bucket_id='jm-contest-photos' and ((storage.foldername(name))[1]=auth.uid()::text or public.jm_is_admin()));
drop policy if exists "Customer deletes own contest photos" on storage.objects;
create policy "Customer deletes own contest photos" on storage.objects for delete to authenticated
using(bucket_id='jm-contest-photos' and (storage.foldername(name))[1]=auth.uid()::text);

grant execute on function public.jm_attach_referral(uuid,text) to authenticated;
grant execute on function public.jm_redeem_coupon(uuid,text) to authenticated;

create unique index if not exists jm_one_photo_winner_per_month on public.jm_photo_entries(competition_month) where status='Winner';
