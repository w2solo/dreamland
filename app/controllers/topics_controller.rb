# frozen_string_literal: true

class TopicsController < ApplicationController
  include Topics::ListActions

  before_action :authenticate_user!, only: %i[new edit create update destroy
    favorite unfavorite follow unfollow
    action favorites]
  load_and_authorize_resource only: %i[new edit create update destroy favorite unfavorite follow unfollow]
  before_action :set_topic, only: %i[edit read update destroy follow unfollow action ban]

  def index
    @suggest_topics = []
    if params[:page].to_i <= 1
      @suggest_topics = topics_scope.suggest.includes(:node).limit(3)
    end
    @topics = topics_scope.without_suggest.last_actived.includes(:node).page(params[:page])
    @page_title = t("menu.topics")
    @read_topic_ids = []
    if current_user
      @read_topic_ids = current_user.filter_readed_topics(@topics + @suggest_topics)
    end
    prepare_index_sidebar
  end

  def feed
    @topics = Topic.recent.without_ban.without_hide_nodes.includes(:node, :user, :last_reply_user).limit(20)
    render layout: false if stale?(@topics)
  end

  def node
    @node = Node.find(params[:id])
    @topics = topics_scope(@node.topics, without_nodes: false).last_actived.page(params[:page])
    @page_title = "#{@node.name} &raquo; #{t("menu.topics")}"
    @page_title = [@node.name, t("menu.topics")].join(" · ")
    prepare_index_sidebar
    render action: "index"
  end

  def node_feed
    @node = Node.find(params[:id])
    @topics = @node.topics.recent.limit(20)
    render layout: false if stale?([@node, @topics])
  end

  def show
    @topic = Topic.unscoped.includes(:user, :product).find(params[:id])
    render_404 if @topic.deleted?

    @node = @topic.node
    @show_raw = params[:raw] == "1"
    @can_reply = can?(:create, Reply)

    @replies = Reply.unscoped.where(topic_id: @topic.id).order(:id).all
    @user_like_reply_ids = current_user&.like_reply_ids_by_replies(@replies) || []

    @has_followed = current_user&.follow_topic?(@topic)
    @has_favorited = current_user&.favorite_topic?(@topic)

    prepare_show_context
  end

  def read
    @topic.hits.incr(1)
    current_user&.read_topic(@topic)
    render plain: "1"
  end

  def new
    if params[:node].to_i == Setting.product_node_id.to_i || params[:intent] == "product"
      redirect_to new_product_path
      return
    end

    @topic = Topic.new(user_id: current_user.id)
    @intent = params[:intent].presence
    unless params[:node].blank?
      @topic.node_id = params[:node]
      @node = Node.find_by_id(params[:node])
      render_404 if @node.blank?
    end

    if @intent.present?
      suggested = Node.suggested_for_intent(@intent)
      @topic.node_id = suggested.id if suggested && @topic.node_id.blank?
    end
  end

  def edit
    @node = @topic.node
  end

  def create
    @topic = Topic.new(topic_params)
    @topic.user_id = current_user.id
    @topic.node_id = params[:node] || topic_params[:node_id]
    @topic.team_id = ability_team_id
    if @topic.node_id.to_i == Setting.product_node_id.to_i
      redirect_to new_product_path, alert: t("products.use_launch_form")
      return
    end
    current_user.change_score(:create_topic) if @topic.save
  end

  def preview
    @body = params[:body]

    respond_to do |format|
      format.json
    end
  end

  def update
    if can?(:change_node, @topic)
      @topic.node_id = topic_params[:node_id]

      if @topic.node_id_changed? && can?(:lock_node, @topic)
        # Lock node when admin update
        @topic.lock_node = true
      end
    end
    @topic.team_id = ability_team_id
    @topic.title = topic_params[:title]
    @topic.body = topic_params[:body]
    @topic.feedback_wanted = topic_params[:feedback_wanted] if topic_params.key?(:feedback_wanted)
    @topic.save
  end

  def destroy
    topic_user = @topic.user
    @topic.destroy_by(current_user)
    topic_user.change_score(:delete_topic)
    redirect_to(topics_path, notice: t("topics.delete_topic_success"))
  end

  def favorite
    current_user.favorite_topic(params[:id])
    render plain: "1"
  end

  def unfavorite
    current_user.unfavorite_topic(params[:id])
    render plain: "1"
  end

  def follow
    current_user.follow_topic(@topic)
    render plain: "1"
  end

  def unfollow
    current_user.unfollow_topic(@topic)
    render plain: "1"
  end

  def ban
    authorize! :ban, @topic
  end

  def action
    authorize! params[:type].to_sym, @topic

    case params[:type]
    when "excellent"
      @topic.excellent!
      @topic.user.change_score(:add_precision)
      redirect_to @topic, notice: t("topics.excellent_successfully")
    when "normal"
      @topic.normal!
      @topic.user.change_score(:remove_precision)
      redirect_to @topic, notice: t("topics.normal_successfully")
    when "ban"
      params[:reason_text] ||= params[:reason] || ""
      @topic.ban!(reason: params[:reason_text].strip)
      @topic.user.change_score(:topic_break_rule)
      redirect_to @topic, notice: t("topics.ban_successfully")
    when "close"
      @topic.close!
      redirect_to @topic, notice: t("topics.close_successfully")
    when "open"
      @topic.open!
      redirect_to @topic, notice: t("topics.reopen_successfully")
    end
  end

  private

  def set_topic
    @topic ||= Topic.find(params[:id])
  end

  def topic_params
    params.require(:topic).permit(:title, :body, :node_id, :team_id, :feedback_wanted)
  end

  # 社区列表右栏：热门节点；列表里作者名后的船名
  def prepare_index_sidebar
    @current = ["/topics"]
    hidden = Topic.topic_index_hide_node_ids + [Setting.product_node_id.to_i]
    @hot_nodes = Node.where.not(id: hidden).hots.limit(10).to_a
    load_captains(Array(@topics) + Array(@suggest_topics))
  end

  # 帖子页：作品帖展开成作品详情，航行日志挂回所属的船，正文里提到的站内作品展开成卡片
  def prepare_show_context
    @product = @topic.product
    @log_product = @topic.log_product
    @current = [(@product || @log_product).present? ? "/products" : "/topics"]

    owner_products = @topic.user ? @topic.user.products.launched.includes(:topic).by_launch.to_a : []
    @author_products = owner_products.reject { |p| p.id == @product&.id }.first(3)

    if @product
      @logs = @product.logs.includes(:user).limit(30).to_a
      @boosters = @topic.like_by_users.order("actions.id desc").limit(14).to_a
      @following_product = current_user&.follow_product?(@product)
    end

    linked_ids = @topic.body.to_s.scan(%r{/topics/(\d+)}).flatten.map(&:to_i).uniq - [@topic.id]
    @mentioned_products = if linked_ids.any?
      Product.launched.where(topic_id: linked_ids).includes(:user, :topic).limit(3).to_a
    else
      []
    end
  end

  def ability_team_id
    team = Team.find_by_id(topic_params[:team_id])
    return nil if team.blank?
    return nil if cannot?(:show, team)
    team.id
  end
end
