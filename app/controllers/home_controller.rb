# frozen_string_literal: true

class HomeController < ApplicationController
  include TopicScoping

  before_action :authenticate_user!, only: [:check_in]

  FEED_TABS = %w[logs feedback discuss].freeze

  # 首页 · 船坞：本周下水 + 船坞动态 + 我的船
  def index
    @current = ["/"]
    week = Product.current_week_range

    # 首页用“最近 7 天”而不是自然周，避免周一早上首页空空如也；助航榜和周报仍按自然周
    recent = Product.launched.where("products.launched_at >= ?", 7.days.ago)
    @weekly_count = recent.count
    @weekly_products = recent.reorder(Arel.sql("topics.likes_count DESC, products.launched_at DESC"))
      .includes(:user, :topic).limit(4).to_a

    @tab = params[:tab].presence_in(FEED_TABS) || "all"
    @topics = feed_scope(@tab).last_actived.includes(:node, :log_product).page(params[:page])
    load_captains(@topics)
    @read_topic_ids = current_user ? current_user.filter_readed_topics(@topics) : []

    if current_user
      @my_products = Product.with_period_boosts(week).where(user_id: current_user.id)
        .preload(:topic).order(Arel.sql("products.launched_at DESC")).limit(4).to_a
    end

    log_counts = Topic.without_ban.ship_logs.where(created_at: week).group(:user_id)
      .order(Arel.sql("count_all DESC")).limit(3).count
    users = User.where(id: log_counts.keys).index_by(&:id)
    @diligent_captains = log_counts.map { |uid, count| [users[uid], count] }.select(&:first)
  end

  def uploads
    return render_404 if Rails.env.production?

    # This is a temporary solution for help generate image thumb
    # that when you use :file upload_provider and you have no Nginx image_filter configurations.
    # DO NOT use this in production environment.
    format, version = params[:format].split("!")
    filename = [params[:path], format].join(".")
    pragma = request.headers["Pragma"] == "no-cache"
    thumb = Homeland::ImageThumb.new(filename, version, pragma: pragma)
    if thumb.exists?
      send_file thumb.outpath, type: "image/jpeg", disposition: "inline"
    else
      render plain: "File not found", status: 404
    end
  end

  def error_404
    render_404
  end

  def markdown
  end

  def status
    render plain: "OK #{Time.now.iso8601}"
  end

  def sitemap
    @products = Product.launched.includes(:topic).by_launch.limit(2000)
    @topics = Topic.without_ban.where("created_at > ?", 90.days.ago).recent.limit(2000)
    expires_in 1.hour, public: true
    render layout: false, content_type: "application/xml"
  end

  def check_in
    if !@current_user.show_signin?
      render plain: "0"
    else
      Rails.cache.write("check_in:user_id#{@current_user.id}", Time.current.strftime("%F"))
      @current_user.change_score("signin")
      render plain: "1"
    end
  end

  private

  def feed_scope(tab)
    scope = topics_scope
    case tab
    when "logs" then scope.ship_logs
    when "feedback" then scope.seeking_feedback
    when "discuss" then scope.where(log_product_id: nil).where.not(node_id: Setting.product_node_id.to_i)
    else scope
    end
  end
end
