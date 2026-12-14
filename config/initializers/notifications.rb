# frozen_string_literal: true

# notifications Config
Notifications.configure do
  # Class name of you User model, default: 'User'
  # self.user_class = 'User'

  # Method of user name in User model, default: 'name'
  self.user_name_method = "login"

  # Method of user avatar in User model, default: nil
  self.user_avatar_url_method = "large_avatar_url"

  # Method name of user profile page path, in User model, default: 'profile_url'
  self.user_profile_url_method = "profile_url"

  # authenticate_user method in your Controller, default: 'authenticate_user!'
  # If you use Devise, authenticate_user! is correct
  self.authenticate_user_method = "authenticate_user!"

  # current_user method name in your Controller, default: 'current_user'
  # If you use Devise, current_user is correct
  # self.current_user_method = 'current_user'
end

# 通知中心按来源分类（?category=ships|replies|following|system），见 Notification::CATEGORIES
Rails.application.config.to_prepare do
  Notifications::NotificationsController.class_eval do
    before_action :load_notification_categories, only: :index

    private

    def notifications
      raise "You need reqiure user login for /notifications page." unless current_user
      scope = Notification.where(user_id: current_user.id)
      types = Notification::CATEGORIES[params[:category]]
      types ? scope.where(notify_type: types) : scope
    end

    def load_notification_categories
      @category = params[:category].presence_in(Notification::CATEGORIES.keys) || "all"
      unread = Notification.where(user_id: current_user.id, read_at: nil).group(:notify_type).count
      @category_unread = Notification::CATEGORIES.transform_values { |types| unread.values_at(*types).compact.sum }
      @category_unread["all"] = unread.values.sum
    end
  end
end
