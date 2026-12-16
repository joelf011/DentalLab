-- Teste das funções da comunicação (03_funcoes.sql): comentários, ficheiros e notificações,
-- e dos avisos de mensagem nova e de etapa atribuída (triggers T9 e T10, 05_triggers.sql).
--
-- Como usar: abrir no Query Tool da BD abd_lab_cd e correr tudo (F5).
-- Os resultados aparecem no separador "Messages".
-- No fim, tudo é desfeito (ROLLBACK): a BD fica exatamente como estava.
-- Precisa dos dados de exemplo (07_dados_exemplo.sql): usa a primeira ordem e o primeiro trabalho.

-- Desfaz alguma transação que tenha ficado a meio neste separador (se não houver, só dá um aviso).
ROLLBACK;

BEGIN;

DO $$
DECLARE
    v_admin    bigint;
    v_ordem    bigint;
    v_trabalho bigint;
    v_id       bigint;
    v_tipo     bigint;
    v_clinica  bigint;
    v_colab    bigint;
    v_etapa    bigint;
    v_anexo    bigint;
    v_alheio   bigint;
    n          integer;
BEGIN
    SELECT id INTO v_admin FROM vw_utilizador WHERE cargo = 'Administrador' AND ativo ORDER BY id LIMIT 1;
    SELECT id INTO v_ordem FROM vw_ordem_trabalho ORDER BY id LIMIT 1;
    SELECT id INTO v_trabalho FROM vw_trabalho WHERE ordem_trabalho_id = v_ordem ORDER BY id LIMIT 1;

    -- 1. Comentário da ordem (a clínica vê-o) e nota interna do trabalho
    v_id := fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem,
                               p_utilizador_id => v_admin, p_conteudo => 'A cor fica A2.');
    RAISE NOTICE '1. Comentário % na ordem %', v_id, v_ordem;
    v_id := fn_comentario_crud('CREATE', NULL, p_trabalho_id => v_trabalho,
                               p_utilizador_id => v_admin, p_conteudo => 'Rever a margem.');
    RAISE NOTICE '1. Nota % no trabalho %', v_id, v_trabalho;

    -- 2. Na ordem e no trabalho ao mesmo tempo: tem de dar erro
    BEGIN
        PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem, p_trabalho_id => v_trabalho,
                                   p_utilizador_id => v_admin, p_conteudo => 'x');
        RAISE NOTICE '2. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '2. Erro esperado: %', SQLERRM;
    END;

    -- 3. Comentário vazio: tem de dar erro
    BEGIN
        PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem,
                                   p_utilizador_id => v_admin, p_conteudo => '   ');
        RAISE NOTICE '3. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '3. Erro esperado: %', SQLERRM;
    END;

    -- 4. Editar preenche data_edicao (trigger); eliminar esconde-o da vista
    PERFORM fn_comentario_crud('UPDATE', v_id, p_conteudo => 'Rever a margem distal.');
    SELECT count(*) INTO n FROM vw_comentario WHERE id = v_id AND data_edicao IS NOT NULL;
    RAISE NOTICE '4. Editado com data_edicao: % (esperado: 1)', n;
    PERFORM fn_comentario_crud('DELETE', v_id);
    SELECT count(*) INTO n FROM vw_comentario WHERE id = v_id;
    RAISE NOTICE '4. Depois de eliminado, na vista: % (esperado: 0)', n;

    -- 5. Ficheiro de uma ordem, e eliminar
    SELECT id INTO v_tipo FROM vw_tipo_ficheiro WHERE designacao = 'Fotografia';
    v_id := fn_ficheiro_crud('CREATE', NULL, p_tipo_ficheiro_id => v_tipo, p_ordem_trabalho_id => v_ordem,
                             p_carregado_por => v_admin, p_nome => 'sorriso.jpg', p_localizacao => 'abc.jpg');
    SELECT count(*) INTO n FROM vw_ficheiro WHERE id = v_id AND tipo = 'Fotografia';
    RAISE NOTICE '5. Ficheiro % na vista: % (esperado: 1)', v_id, n;
    PERFORM fn_ficheiro_crud('DELETE', v_id);
    SELECT count(*) INTO n FROM vw_ficheiro WHERE id = v_id;
    RAISE NOTICE '5. Depois de eliminado, na vista: % (esperado: 0)', n;

    -- 6. Ficheiro sem ordem nem trabalho: tem de dar erro
    BEGIN
        PERFORM fn_ficheiro_crud('CREATE', NULL, p_tipo_ficheiro_id => v_tipo,
                                 p_carregado_por => v_admin, p_nome => 'x.pdf', p_localizacao => 'x.pdf');
        RAISE NOTICE '6. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '6. Erro esperado: %', SQLERRM;
    END;

    -- 7. Notificações: marcar todas as do administrador como lidas
    CALL pr_marcar_notificacoes_lidas(v_admin);
    SELECT count(*) INTO n FROM vw_notificacao WHERE utilizador_id = v_admin AND NOT lida;
    RAISE NOTICE '7. Notificações por ler do administrador: % (esperado: 0)', n;

    -- 8. Aviso de mensagem nova na ordem
    SELECT u.id INTO v_clinica
    FROM vw_utilizador u
    JOIN vw_ordem_trabalho o ON o.cliente_id = u.cliente_id
    WHERE o.id = v_ordem AND u.ativo
    ORDER BY u.id LIMIT 1;
    CALL pr_marcar_notificacoes_lidas(v_clinica);

    -- a clínica escreve: o administrador é avisado
    PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem,
                               p_utilizador_id => v_clinica, p_conteudo => 'Podem antecipar a entrega?');
    SELECT count(*) INTO n FROM vw_notificacao
     WHERE utilizador_id = v_admin AND NOT lida AND mensagem LIKE 'Nova mensagem de %';
    RAISE NOTICE '8. A clínica escreveu: avisos ao administrador: % (esperado: 1)', n;

    -- o laboratório escreve: a clínica é avisada
    PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem,
                               p_utilizador_id => v_admin, p_conteudo => 'Sim, fica para sexta.');
    SELECT count(*) INTO n FROM vw_notificacao
     WHERE utilizador_id = v_clinica AND NOT lida AND mensagem LIKE 'Nova mensagem do laboratório%';
    RAISE NOTICE '8. O laboratório escreveu: avisos à clínica: % (esperado: 1)', n;

    -- uma nota interna do trabalho não avisa a clínica
    PERFORM fn_comentario_crud('CREATE', NULL, p_trabalho_id => v_trabalho,
                               p_utilizador_id => v_admin, p_conteudo => 'Só para o laboratório.');
    SELECT count(*) INTO n FROM vw_notificacao WHERE utilizador_id = v_clinica AND NOT lida;
    RAISE NOTICE '8. Depois de uma nota interna, avisos à clínica: % (esperado: 1)', n;

    -- 9. Aviso de etapa atribuída
    SELECT id INTO v_colab FROM vw_utilizador WHERE cargo = 'Colaborador' AND ativo ORDER BY id LIMIT 1;
    CALL pr_marcar_notificacoes_lidas(v_colab);
    -- o administrador atribui uma etapa à colaboradora: ela é avisada
    CALL pr_definir_utilizador(v_admin);
    SELECT id INTO v_etapa FROM vw_etapa_trabalho WHERE trabalho_id = v_trabalho ORDER BY ordem DESC LIMIT 1;
    PERFORM fn_etapa_trabalho_crud('UPDATE', v_etapa, p_responsavel_id => v_colab);
    SELECT count(*) INTO n FROM vw_notificacao
     WHERE utilizador_id = v_colab AND NOT lida AND mensagem LIKE 'Ficou com a etapa%';
    RAISE NOTICE '9. Etapa atribuída pelo administrador: avisos à colaboradora: % (esperado: 1)', n;
    -- a colaboradora fica ela própria com outra etapa: não há aviso
    CALL pr_definir_utilizador(v_colab);
    SELECT id INTO v_etapa FROM vw_etapa_trabalho WHERE trabalho_id = v_trabalho ORDER BY ordem DESC OFFSET 1 LIMIT 1;
    PERFORM fn_etapa_trabalho_crud('UPDATE', v_etapa, p_responsavel_id => v_colab);
    SELECT count(*) INTO n FROM vw_notificacao
     WHERE utilizador_id = v_colab AND NOT lida AND mensagem LIKE 'Ficou com a etapa%';
    RAISE NOTICE '9. Depois de ficar ela própria com outra: avisos: % (esperado: 1)', n;

    -- 10. Anexos de uma nota: ficam ligados à nota, não se apagam sozinhos e saem com a nota
    v_anexo := fn_ficheiro_crud('CREATE', NULL, p_tipo_ficheiro_id => v_tipo, p_ordem_trabalho_id => v_ordem,
                                p_carregado_por => v_admin, p_nome => 'cor.jpg', p_localizacao => 'cor.jpg');
    v_id := fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem, p_utilizador_id => v_admin,
                               p_conteudo => 'Segue a cor.' || chr(10) || 'Anexo: cor.jpg',
                               p_ficheiros => ARRAY[v_anexo]);
    SELECT count(*) INTO n FROM vw_ficheiro WHERE id = v_anexo AND comentario_id = v_id;
    RAISE NOTICE '10. Anexo ligado à nota: % (esperado: 1)', n;

    -- o mesmo ficheiro noutra nota: tem de dar erro
    BEGIN
        PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem, p_utilizador_id => v_admin,
                                   p_conteudo => 'Outra vez', p_ficheiros => ARRAY[v_anexo]);
        RAISE NOTICE '10. FALHOU: o anexo ficou em duas notas';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '10. Erro esperado (anexo já de outra nota): %', SQLERRM;
    END;

    -- um ficheiro enviado pela clínica não pode ser anexo de uma nota do laboratório
    v_alheio := fn_ficheiro_crud('CREATE', NULL, p_tipo_ficheiro_id => v_tipo, p_ordem_trabalho_id => v_ordem,
                                 p_carregado_por => v_clinica, p_nome => 'x.jpg', p_localizacao => 'x.jpg');
    BEGIN
        PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem, p_utilizador_id => v_admin,
                                   p_conteudo => 'Com o ficheiro da clínica', p_ficheiros => ARRAY[v_alheio]);
        RAISE NOTICE '10. FALHOU: ficou anexo o ficheiro de outra pessoa';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '10. Erro esperado (ficheiro de outra pessoa): %', SQLERRM;
    END;

    -- apagar o anexo sozinho: tem de dar erro (apaga-se com a nota)
    BEGIN
        PERFORM fn_ficheiro_crud('DELETE', v_anexo);
        RAISE NOTICE '10. FALHOU: o anexo foi apagado sem a nota';
    EXCEPTION WHEN object_not_in_prerequisite_state THEN
        RAISE NOTICE '10. Erro esperado (anexo de uma nota): %', SQLERRM;
    END;

    -- apagar a nota: o anexo sai com ela; o ficheiro solto fica
    PERFORM fn_comentario_crud('DELETE', v_id);
    SELECT count(*) INTO n FROM vw_ficheiro WHERE id = v_anexo;
    RAISE NOTICE '10. Depois de apagar a nota, o anexo na vista: % (esperado: 0)', n;
    SELECT count(*) INTO n FROM vw_ficheiro WHERE id = v_alheio;
    RAISE NOTICE '10. O ficheiro solto continua na vista: % (esperado: 1)', n;

    RAISE NOTICE 'Teste terminado sem problemas.';
END
$$;

-- Desfaz tudo o que o teste criou.
ROLLBACK;
