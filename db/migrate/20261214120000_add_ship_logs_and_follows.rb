# frozen_string_literal: true

class AddShipLogsAndFollows < ActiveRecord::Migration[6.1]
  def change
    # 航行日志：挂在某艘船（作品）下面的帖子
    add_column :topics, :log_product_id, :integer
    add_index :topics, :log_product_id

    # 作者勾选“求反馈”的帖子
    add_column :topics, :feedback_wanted, :boolean, default: false, null: false

    # 关注这艘船的人数
    add_column :products, :followers_count, :integer, default: 0, null: false
  end
end
