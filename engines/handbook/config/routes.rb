Handbook::Engine.routes.draw do
  # Reading help: public, filtered by the visitor's roles. HTML and JSON alike.
  root "home#index"
  resources :pages, only: [:show]

  # Editing help: editors only (H2)
  resources :sections, except: [:show] do
    patch :move, on: :member
    resources :pages, only: [:new, :create]
  end
  resources :pages, only: [:edit, :update, :destroy] do
    patch :move, on: :member
    resources :entries, only: [:new, :create]
  end
  resources :entries, only: [:edit, :update, :destroy] do
    patch :move, on: :member
  end
end
