# frozen_string_literal: true

module Topics
  module ListActions
    extend ActiveSupport::Concern

    included do
      include TopicScoping
    end

    # GET /topics/popular
    # GET /topics/no_reply
    %i[no_reply popular].each do |name|
      define_method(name) do
        @topics = topics_scope.send(name).last_actived.page(params[:page])

        render_index(name)
      end
    end

    # GET /topics/last_reply
    def last_reply
      @topics = topics_scope.last_reply.page(params[:page])
      render_index("last_reply")
    end

    # GET /topics/favorites
    def favorites
      @topics = topics_scope(current_user.favorite_topics).page(params[:page])
      render_index("favorites")
    end

    # GET /topics/last
    def last
      @topics = topics_scope.recent.page(params[:page])
      render_index("recent")
    end

    # GET /topics/banned
    def banned
      @topics = Topic.ban.recent.page(params[:page])
      render_index("banned")
    end

    # GET /topics/excellent
    def excellent
      @topics = topics_scope.excellent.recent.page(params[:page])
      render_index("excellent")
    end

    def newproduct
      redirect_to products_path, status: :moved_permanently
    end

    private

    def render_index(name)
      @page_title = [t("topics.topic_list.#{name}"), t("menu.topics")].join(" · ")
      prepare_index_sidebar
      render action: "index"
    end
  end
end
