select o.* from public.v_available_offerings o
where exists (select from public.model_category_links l join public.model_categories c on c.id=l.category_id
              where l.model_id=o.model_id and c.is_active and c.name in ('Диалог','Анализ'))
  and exists (select from public.model_capabilities l join public.capabilities c on c.id=l.capability_id
              where l.model_id=o.model_id and c.is_active and c.name in ('Текст','JSON'))
order by o.offering_id;
