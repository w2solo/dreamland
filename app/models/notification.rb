# frozen_string_literal: true

# Auto generate with notifications gem.
class Notification < ActiveRecord::Base
  include Notifications::Model

  after_create :realtime_push_to_client
  after_update :realtime_push_to_client

  def realtime_push_to_client
    if user
      Notification.realtime_push_to_client(user)
      PushJob.perform_later(user_id, apns_note)
    end
  end

  def self.realtime_push_to_client(user)
    message = {count: Notification.unread_count(user)}
    ActionCable.server.broadcast("notifications_count/#{user.id}", message)
  end

  def apns_note
    @note ||= {alert: notify_title, badge: Notification.unread_count(user)}
  end

  def notify_title
    return "" if actor.blank?
    if notify_type == "topic"
      I18n.t("notifications.created_topic", actor: actor.login, target: target.title)
    elsif notify_type == "topic_reply"
      I18n.t("notifications.created_reply", actor: actor.login, target: second_target.title)
    elsif notify_type == "follow"
      I18n.t("notifications.followed_you", actor: actor.login)
    elsif notify_type == "mention"
      I18n.t("notifications.mentioned_you", actor: actor.login)
    elsif notify_type == "node_changed"
      I18n.t("notifications.node_changed", node: second_target.name)
    elsif notify_type == "product_log"
      I18n.t("notifications.product_logged", product: second_target&.name.to_s, target: target&.title.to_s)
    elsif notify_type == "product_boost"
      I18n.t("notifications.product_boosted", product: target&.name.to_s)
    else
      ""
    end
  end

  # 通知中心左侧的分类
  CATEGORIES = {
    "ships" => %w[product_boost],
    "replies" => %w[topic_reply mention comment],
    "following" => %w[product_log topic],
    "system" => %w[follow node_changed team_invite]
  }.freeze

  # 同一艘船当天的助航合并成一条未读通知，只更新最后一位助航的人
  def self.notify_product_boost(topic, actor)
    product = topic.product
    return if product.blank? || actor.blank?
    return if product.user_id == actor.id

    note = Notification.where(
      user_id: product.user_id, notify_type: "product_boost",
      target_type: "Product", target_id: product.id, read_at: nil
    ).where("created_at >= ?", Time.zone.now.beginning_of_day).first

    if note
      note.update(actor_id: actor.id, updated_at: Time.now)
    else
      Notification.create(
        user_id: product.user_id, actor_id: actor.id, notify_type: "product_boost",
        target: product, second_target: topic
      )
    end
  end

  # 合并通知覆盖的助航次数：从这条通知创建当天到现在
  def boost_count
    return 0 unless notify_type == "product_boost" && target.is_a?(Product) && target.topic_id
    Action.where(
      action_type: "like", target_type: "Topic", target_id: target.topic_id,
      created_at: created_at.beginning_of_day..Time.now
    ).count
  end

  def self.notify_follow(user_id, follower_id)
    opts = {
      notify_type: "follow",
      user_id: user_id,
      actor_id: follower_id
    }
    return if Notification.where(opts).count > 0
    Notification.create opts
  end
end
