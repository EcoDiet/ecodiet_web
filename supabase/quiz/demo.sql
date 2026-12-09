-- Quiz de DÉMONSTRATION, pour essayer l'écran des quiz sur le projet de TEST.
-- Ne pas l'appliquer en production : le vrai contenu sera écrit puis relu par
-- un humain (phase 5 de MIGRATION_SUPABASE.md).
--
-- Le contenu des quiz est une donnée, comme le catalogue : il n'est pas dans
-- les migrations, qui décrivent la structure de la base.
--
-- Appliquer :  supabase db query --remote --yes --file supabase/quiz/demo.sql
-- Rejouable : ne fait rien si le quiz existe déjà.

begin;

with quiz_cree as (
  insert into public.quiz (title, description, difficulty)
  select 'Bases de nutrition (démo)', 'Trois questions pour tester les bases.', 1
  where not exists (
    select 1 from public.quiz where title = 'Bases de nutrition (démo)'
  )
  returning quiz_id
),
questions (ordre, texte, explication) as (
  values
    (1, 'Quel macronutriment fournit le plus d''énergie par gramme ?',
        'Les lipides apportent environ 9 kcal par gramme, contre environ 4 pour les glucides et les protéines.'),
    (2, 'Quel aliment est généralement le plus riche en fibres ?',
        'Les légumes secs, comme les lentilles, sont riches en fibres.'),
    (3, 'Pourquoi varier les sources de protéines ?',
        'Cela diversifie les apports en acides aminés et en micronutriments.')
),
questions_creees as (
  insert into public.quiz_question (quiz_id, question_text, explanation, order_index)
  select quiz_cree.quiz_id, questions.texte, questions.explication, questions.ordre
  from quiz_cree, questions
  returning question_id, order_index
),
reponses (question, ordre, texte, juste) as (
  values
    (1, 1, 'Glucides', false), (1, 2, 'Protéines', false),
    (1, 3, 'Lipides', true), (1, 4, 'Eau', false),
    (2, 1, 'Soda', false), (2, 2, 'Lentilles', true),
    (2, 3, 'Beurre', false), (2, 4, 'Sucre blanc', false),
    (3, 1, 'Pour éviter la monotonie nutritionnelle', true),
    (3, 2, 'Pour supprimer tous les glucides', false),
    (3, 3, 'Pour manger moins de légumes', false),
    (3, 4, 'Pour remplacer l''eau', false)
)
insert into public.quiz_option (question_id, option_text, is_correct, order_index)
select questions_creees.question_id, reponses.texte, reponses.juste, reponses.ordre
from questions_creees
join reponses on reponses.question = questions_creees.order_index;

commit;
