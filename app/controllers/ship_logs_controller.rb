# frozen_string_literal: true

# 航行日志：船长给自己的船写的开发进展，本质是挂在船下面的帖子
class ShipLogsController < ApplicationController
  before_action :authenticate_user!
  before_action :load_products

  def new
    authorize! :create, Topic
    if @products.empty?
      redirect_to new_product_path, notice: t("ship_logs.need_product")
      return
    end

    selected = @products.find { |p| p.id == params[:product_id].to_i } || @products.first
    @topic = Topic.new(log_product: selected)
  end

  def create
    authorize! :create, Topic
    @topic = Topic.new(log_params)
    @topic.user = current_user
    @topic.node = Node.ship_log_node

    if @topic.save
      current_user.change_score(:create_topic)
      redirect_to topic_path(@topic), notice: t("ship_logs.create_success")
    else
      render :new
    end
  end

  private

  def load_products
    @current = ["/products"]
    @products = current_user.products.launched.includes(:topic).by_launch.to_a
  end

  def log_params
    params.require(:topic).permit(:log_product_id, :title, :body, :feedback_wanted)
  end
end
