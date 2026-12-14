# frozen_string_literal: true

class ProductsController < ApplicationController
  before_action :authenticate_user!, only: %i[new create edit update follow unfollow]
  load_and_authorize_resource except: %i[index]
  before_action :set_product, only: %i[edit update]

  SORTS = %w[boosts newest updated].freeze
  RANGES = {"week" => -> { Product.current_week_range }, "month" => -> { 1.month.ago..Time.zone.now }}.freeze

  # 造船台：本周助航榜 + 按状态 / 排序 / 时间筛选的作品目录
  def index
    authorize! :read, Product
    @page_title = t("menu.products")

    @status = params[:status].presence_in(Product.statuses.keys)
    @sort = params[:sort].presence_in(SORTS) || "boosts"
    @range = params[:range].presence_in(RANGES.keys) || "all"

    base = Product.launched
    base = base.where(launched_at: RANGES[@range].call) if RANGES[@range]
    @status_counts = base.group(:status).count
    @total_count = Product.launched.count

    scope = @status ? base.where(status: @status) : base
    scope = case @sort
    when "newest" then scope.by_launch
    when "updated" then scope.order(Arel.sql("products.updated_at DESC"))
    else scope.order(Arel.sql("topics.likes_count DESC, products.launched_at DESC"))
    end
    @products = scope.includes(:user, :topic).page(params[:page]).per(24)
    @latest_logs = Product.latest_logs_for(@products)

    @ranking = Product.boost_ranking(Product.current_week_range, limit: 6).to_a
    @weekly_count = Product.this_week.count
  end

  def follow
    current_user.follow_product(@product)
    render plain: @product.reload.followers_count
  end

  def unfollow
    current_user.unfollow_product(@product)
    render plain: @product.reload.followers_count
  end

  def show
    if @product.topic
      redirect_to @product.topic
    else
      render_404
    end
  end

  def new
    @product = current_user.products.new(status: :shipped)
  end

  def create
    @product = current_user.products.new(product_params.except(:body, :feedback_wanted))
    @product.body = product_params[:body]
    @product.feedback_wanted = product_params[:feedback_wanted]
    if @product.publish
      redirect_to @product.topic, notice: t("products.create_success")
    else
      render :new
    end
  end

  def edit
  end

  def update
    if @product.update_launch(product_params.to_h.symbolize_keys)
      redirect_to @product.topic || products_path, notice: t("products.update_success")
    else
      render :edit
    end
  end

  private

  def set_product
    @product = Product.find(params[:id])
  end

  def product_params
    permitted = params.require(:product).permit(:name, :tagline, :url, :cover, :cover_cache, :status, :body, :feedback_wanted)
    permitted.delete(:cover) if permitted[:cover].blank?
    permitted
  end
end
