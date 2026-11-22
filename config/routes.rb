Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  resources :media_items, only: %i[index create destroy]
  root "media_items#index"

  get "up" => "rails/health#show", as: :rails_health_check
end
