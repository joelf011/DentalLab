import React from 'react'
import ReactDOM from 'react-dom/client'
import App from './App'
import AvisoAtualizacao from './components/AvisoAtualizacao'
import './index.css'
import { ThemeProvider } from './theme'

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <ThemeProvider>
      <App />
      <AvisoAtualizacao />
    </ThemeProvider>
  </React.StrictMode>,
)
