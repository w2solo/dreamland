# frozen_string_literal: true

class User
  module Followable
    extend ActiveSupport::Concern

    included do
      action_store :follow, :topic
      action_store :follow, :user, counter_cache: "followers_count",
                                   user_counter_cache: "following_count"
      # 关注这艘船：船长发航行日志时会收到通知
      action_store :follow, :product, counter_cache: "followers_count"
    end

    def follow_user(user)
      return unless user
      create_action(:follow, target: user)
      Notification.notify_follow(user.id, id)
    end
  end
end
