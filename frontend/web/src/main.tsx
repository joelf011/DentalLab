import React from 'react'
import ReactDOM from 'react-dom/client'
import App from './App'
import AvisoAtualizacao from './components/AvisoAtualizacao'
import AvisoSemLigacao from './components/AvisoSemLigacao'
import './index.css'
import { ThemeProvider } from './theme'

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <ThemeProvider>
      <App />
      <AvisoAtualizacao />
      <AvisoSemLigacao />
    </ThemeProvider>
  </React.StrictMode>,
)
