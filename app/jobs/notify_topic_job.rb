# frozen_string_literal: true

class NotifyTopicJob < ApplicationJob
  queue_as :notifications

  def perform(topic_id)
    topic = Topic.find_by_id(topic_id)
    return if topic&.user.blank?

    notified_user_ids = topic.mentioned_user_ids
    notified_user_ids += notify_product_followers(topic, notified_user_ids)

    follower_ids = topic.user.follow_by_user_ids
    return if follower_ids.empty?

    # Send notification for followers
    default_note = {notify_type: "topic", target_type: "Topic", target_id: topic.id, actor_id: topic.user_id, created_at: Time.now, updated_at: Time.now}

    all_records = []
    follower_ids.each do |uid|
      # Without users that has been notified
      next if notified_user_ids.include?(uid)
      # Without topic author
      next if uid == topic.user_id
      all_records << default_note.merge(user_id: uid)
    end

    all_records.each_slice(100) do |records|
      Notification.insert_all(records)
    end
  end

  private

  # 航行日志：通知关注这艘船的人，返回已通知的用户，避免再收到一条普通的“发帖”通知
  def notify_product_followers(topic, skip_ids)
    product = topic.log_product
    return [] if product.blank?

    user_ids = product.follow_by_user_ids - skip_ids - [topic.user_id]
    now = Time.now
    records = user_ids.map do |uid|
      {notify_type: "product_log", user_id: uid, actor_id: topic.user_id,
       target_type: "Topic", target_id: topic.id,
       second_target_type: "Product", second_target_id: product.id,
       created_at: now, updated_at: now}
    end
    records.each_slice(100) { |batch| Notification.insert_all(batch) }
    user_ids
  end
end
