Rails.application.routes.draw do
  mount Handbook::Engine => "/help"

  # App pages for context tests: recognition, matching and the navbar helper
  root "books#index"
  resources :books, only: [:index, :show, :new]
  get "up" => "rails/health#show"
end
