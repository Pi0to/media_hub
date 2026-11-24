class MediaItemsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_visitor_token

  def index
    @media_items = MediaItem.where(visitor_token: @visitor_token).order(created_at: :desc)
  end

  def create
    @media_item = MediaItem.new(media_item_params.merge(visitor_token: @visitor_token))

    if @media_item.save
      MediaProcessorJob.perform_later(@media_item.id)
      redirect_to root_path
    else
      @media_items = MediaItem.where(visitor_token: @visitor_token).order(created_at: :desc)
      render :index, status: :unprocessable_entity
    end
  end

  def destroy
    @media_item = MediaItem.where(visitor_token: @visitor_token).find(params[:id])
    @media_item.destroy
    redirect_to root_path
  end

  private

  def set_visitor_token
    @visitor_token = cookies.signed.permanent[:visitor_token] ||= SecureRandom.uuid
  end

  def media_item_params
    params.require(:media_item).permit(:url, :format)
  end
end
