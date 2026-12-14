# frozen_string_literal: true

# 帖子列表的公共过滤：去掉被屏蔽的帖子、隐藏节点、用户屏蔽的节点和人。
# 社区列表（TopicsController）和首页船坞动态（HomeController）共用。
module TopicScoping
  extend ActiveSupport::Concern

  private

  def topics_scope(base_scope = Topic, without_nodes: true)
    scope = base_scope.without_ban.fields_for_list
    scope = scope.without_hide_nodes if without_nodes

    if current_user
      scope = scope.without_nodes(current_user.block_node_ids) if without_nodes
      scope = scope.without_users(current_user.block_user_ids)
    end

    # must include :user, because it's uses for _topic.html.erb fragment cache_key
    scope.includes(:user, :log_product)
  end

  # user_id => 这位船长最热的一艘船
  def load_captains(topics)
    @captains = Product.flagships_for(Array(topics).map(&:user_id))
  end
end
